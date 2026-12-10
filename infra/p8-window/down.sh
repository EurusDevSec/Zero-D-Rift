#!/usr/bin/env bash
# Guarded teardown of a P8 window, in the runbook order (first used on P8-L3-20261207-01):
#   P8_SG_DRIFT F1 (drift lab) -> P8_RDS_RECOVERY 4 (recovery lab)
#   -> P4 J1-2 and P6 F1 (every RAG and batch request live in the window: cleanup each, bootstrap secret)
#   -> P6 F2-3 (NodePools, NodeClaims=0, instances=0, EC2NodeClass, zdr-batch) -> P7 F (baseline instances 0)
#   -> P5 E2 (Kyverno, webhooks 0) -> P4 J3 (other apps, root, Argo CD) -> terraform destroy -> inventory.
# Prints only step names, counts and OK/STOP lines (no IDs). Logs go to ~/zdr-p8-raw/<RUN_ID>/.
# The owner can run it alone, without an agent (runbook: docs/runbooks/P8_WINDOW_TEARDOWN.md).
#
# Usage: RUN_ID=P8-L3-YYYYMMDD-NN EXPIRES_AT=YYYY-MM-DDTHH:MM:SSZ bash infra/p8-window/down.sh [from-step [to-step]]
#   steps 1..8; default 1 8. Resume after a STOP with the step it printed. Inventory only: ... down.sh 8 8
# Every step checks the MFA cache first and stops instead of hanging on an expired session.
# A failed read is never taken as "gone" or 0.
set -uo pipefail
export MSYS_NO_PATHCONV=1
export AWS_PROFILE="${AWS_PROFILE:-zdr-tf}" AWS_REGION="${AWS_REGION:-us-east-1}"
command -v kubectl >/dev/null 2>&1 || { [[ -d /r/_Dev_tools/kubectl ]] && export PATH="/r/_Dev_tools/kubectl:$PATH"; }
[[ "${RUN_ID:-}" =~ ^P[89]-L3-[0-9]{8}-[0-9]{2}$ ]] || { echo "STOP  export RUN_ID=P<8-9>-L3-YYYYMMDD-NN (the window being torn down)"; exit 2; }
[[ "${EXPIRES_AT:-}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] || { echo "STOP  export EXPIRES_AT=YYYY-MM-DDTHH:MM:SSZ (from the window request)"; exit 2; }
from="${1:-1}"; to="${2:-8}"
[[ "$from" =~ ^[1-8]$ && "$to" =~ ^[1-8]$ ]] && (( from <= to )) || { echo "STOP  steps are 1..8 and from <= to (got '$from' '$to')"; exit 2; }
export RUN_ID EXPIRES_AT
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"; cd "$R" || exit 2
D="$HOME/zdr-p8-raw/$RUN_ID"; mkdir -p "$D"
REQ="$D/requests.txt"

K() { timeout 330 kubectl --context zdr-eks "$@" </dev/null; }
A() { timeout 60 aws "$@" </dev/null 2>/dev/null | tr -d '\r'; }
mark() { echo "$1 $(date -u +%FT%TZ)" | tee -a "$D/times.txt"; }
die() { echo "STOP  $*"; mark "down_stop"; exit 2; }
step() { (( from <= $1 && $1 <= to )); }
mfa_left() {
  local exp; exp=$(python -I -c "import json,glob,os;print(max(json.load(open(f))['Credentials']['Expiration'] for f in glob.glob(os.path.expanduser('~/.aws/cli/cache/*.json'))))" 2>/dev/null) || { echo 0; return; }
  echo $(( $(date -d "$exp" +%s) - $(date +%s) ))
}
# credential_process asks for a new MFA code about 15 min before the session expires, and AWS or kubectl calls hang
# from then on (cold_memory "MFA and long runs": usable time is about 45 of 60 min). So a step starts only when the
# cache has its own worst-case time plus this margin left.
MFA_MARGIN=900
# guard <worst-case seconds of the step> <step number>
guard() {
  local l need=$(( $1 + MFA_MARGIN )); l=$(mfa_left)
  (( l >= need )) || die "MFA ${l}s left, step $2 needs ${need}s ($1 s work + ${MFA_MARGIN} s before the MFA prompt): owner refreshes MFA, then: bash infra/p8-window/down.sh $2"
  echo "mfa   ${l}s left (step $2 needs ${need}s)"
}
unsync() { K -n argocd patch app "$1" --type json -p '[{"op":"remove","path":"/spec/syncPolicy/automated"}]' >/dev/null 2>&1 || true; }
# Prints "gone", "exists" or "READ_FAILED" for an Argo CD Application.
app_state() { local o; o="$(K -n argocd get app "$1" --ignore-not-found -o name 2>/dev/null)" || { echo READ_FAILED; return; }; [[ -z "$o" ]] && echo gone || echo exists; }
cascade_delete() { # app name, timeout
  unsync "$1"
  case "$(app_state "$1")" in
    gone) echo "OK    app $1 already gone"; return 0 ;;
    READ_FAILED) die "read app $1: READ_FAILED" ;;
  esac
  K -n argocd patch app "$1" --type merge -p '{"metadata":{"finalizers":["resources-finalizer.argocd.argoproj.io"]}}' >/dev/null 2>&1
  K -n argocd delete app "$1" --timeout="${2:-300s}" >/dev/null 2>&1 || die "delete app $1 failed or timed out"
  echo "OK    app $1 deleted"
}
reach() { K get namespace kube-system >/dev/null 2>&1 || die "kubectl cannot reach the cluster. Usual cause: your public IP changed (endpoint_public_access_cidrs in run.tfvars). Runbook section 4"; }
count_or_fail() { local out; out="$("$@" 2>/dev/null)" || { echo READ_FAILED; return; }; printf '%s' "$out" | grep -c .; }

# Requests live in the window (step 3). Read once from the cluster before zdr-requests is deleted and kept in
# $REQ, so a resumed run cleans the same set. Line format: "<rag|batch> <tenant> <name>".
RAG_RE='^[a-z]([a-z0-9-]{0,30}[a-z0-9])?$'          # infra/p4-window/window.sh cleanup rule (and no "--")
BATCH_RE='^[a-z0-9]([-a-z0-9]{0,30}[a-z0-9])?$'     # infra/p6-window/window.sh cleanup rule
list_kind() { K get "$1" -A -o jsonpath='{range .items[*]}{.metadata.namespace}{" "}{.metadata.name}{"\n"}{end}' 2>/dev/null | tr -d '\r'; }
capture_requests() {
  local rag batch
  rag="$(list_kind ragsandbox)" || die "read RAGSandbox list: READ_FAILED (never taken as none; runbook section 3)"
  batch="$(list_kind batchtrainingjob)" || die "read BatchTrainingJob list: READ_FAILED (never taken as none; runbook section 3)"
  { echo "# requests live before zdr-requests delete, $(date -u +%FT%TZ)"
    sed '/^[[:space:]]*$/d; s/^/rag /' <<<"$rag"
    sed '/^[[:space:]]*$/d; s/^/batch /' <<<"$batch"; } > "$REQ.tmp" && mv "$REQ.tmp" "$REQ" || die "write $REQ"
  echo "requests: list read from the cluster and saved"
}
check_requests() {
  local kind t n extra
  while read -r kind t n extra; do
    [[ -z "$kind" || "$kind" == \#* ]] && continue
    [[ -z "$extra" && "$t" =~ ^tenant-(a|b)$ ]] || die "requests.txt: bad line (expected '<rag|batch> tenant-a|tenant-b <name>')"
    case "$kind" in
      rag)   [[ "$n" =~ $RAG_RE && "$n" != *--* ]] || die "requests.txt: unsafe RAG request name" ;;
      batch) [[ "$n" =~ $BATCH_RE ]] || die "requests.txt: unsafe batch request name" ;;
      *)     die "requests.txt: unknown kind '$kind'" ;;
    esac
  done < "$REQ"
}
# 0 = gone (the server said 404), 1 = still there, 2 = read failed.
bucket_state() { local out; out="$(timeout 60 aws s3api head-bucket --bucket "$1" </dev/null 2>&1)" && return 1; grep -qE '\(404\)|Not Found' <<<"$out" && return 0; return 2; }

step 1 && { guard 600 1; reach; mark down_start
  echo "== 1 drift lab"; bash infra/p8-window/drift-lab.sh teardown </dev/null || die "drift-lab teardown"; }
step 2 && { guard 300 2; reach; echo "== 2 recovery lab"; bash infra/p8-window/recovery-lab.sh teardown </dev/null || die "recovery-lab teardown"; mark labs_gone; }
step 3 && { guard 900 3; reach; echo "== 3 requests (RAG and batch)"
  unsync zdr-root
  if [[ -f "$REQ" ]]; then echo "requests: using the saved list (resume)"
  else
    case "$(app_state zdr-requests)" in
      exists) capture_requests ;;
      gone) die "zdr-requests is already gone and no saved list exists: write $REQ by hand (runbook section 3), then: bash infra/p8-window/down.sh 3" ;;
      *) die "read app zdr-requests: READ_FAILED" ;;
    esac
  fi
  check_requests
  echo "requests: rag=$(grep -c '^rag ' "$REQ") batch=$(grep -c '^batch ' "$REQ")"
  cascade_delete zdr-requests 300s
  for i in $(seq 1 40); do
    s=$(count_or_fail K get ragsandbox -A -o name); b=$(count_or_fail K get batchtrainingjob -A -o name)
    m=$(count_or_fail K get managed -A -o name); sj=$(count_or_fail K get scaledjobs -A -o name)
    [[ "$s" == 0 && "$b" == 0 && "$m" == 0 && "$sj" == 0 ]] && break
    (( i == 40 )) && die "ragsandbox=$s batchtrainingjob=$b managed=$m scaledjobs=$sj after 10 min"
    sleep 15
  done
  echo "ragsandbox: $s  batchtrainingjob: $b  managed: $m  scaledjobs: $sj"
  while read -r -u 3 kind t n _; do
    [[ -z "$kind" || "$kind" == \#* ]] && continue
    case "$kind" in
      rag)
        bucket_state "zero-drift-rag-$t-$n"; rc=$?
        case "$rc" in
          0) echo "bucket $t/$n: gone" ;;
          1) die "bucket of $t/$n still present" ;;
          *) die "bucket of $t/$n: READ_FAILED (never taken as gone)" ;;
        esac
        bash infra/p4-window/window.sh cleanup "$t" "$n" </dev/null > "$D/down-cleanup-rag-$t-$n.log" 2>&1 || die "P4 cleanup $t/$n (see down-cleanup-rag-$t-$n.log)"
        echo "OK    P4 cleanup $t/$n" ;;
      batch)
        bash infra/p6-window/window.sh cleanup "$t" "$n" </dev/null > "$D/down-cleanup-batch-$t-$n.log" 2>&1 || die "P6 cleanup $t/$n (see down-cleanup-batch-$t-$n.log)"
        echo "OK    P6 cleanup $t/$n (messages, jobs=0 pods=0)" ;;
    esac
  done 3< "$REQ"
  n=$(A secretsmanager list-secrets --filters Key=name,Values=zero-drift/rag/platform/bootstrap --query 'length(SecretList)' --output text); n=${n:-READ_FAILED}
  if [[ "$n" == 0 ]]; then echo "bootstrap secret: none"
  elif [[ "$n" =~ ^[0-9]+$ ]]; then A secretsmanager delete-secret --secret-id zero-drift/rag/platform/bootstrap --force-delete-without-recovery --query Name --output text >/dev/null && echo "OK    bootstrap secret deleted" || die "bootstrap secret delete"
  else die "bootstrap secret: READ_FAILED"; fi
  mark requests_gone; }
step 4 && { guard 900 4; reach; echo "== 4 batch (Karpenter)"
  unsync zdr-root; unsync zdr-batch
  echo "scaledjobs: $(count_or_fail K get scaledjobs -A -o name)"
  K delete nodepool batch-spot batch-ondemand --ignore-not-found --timeout=600s >/dev/null 2>&1 || die "nodepool delete"
  for i in $(seq 1 60); do
    nc=$(count_or_fail K get nodeclaims -o name)
    ni=$(A ec2 describe-instances --filters Name=tag-key,Values=karpenter.sh/nodepool Name=instance-state-name,Values=pending,running,stopping,stopped,shutting-down --query 'length(Reservations[].Instances[])' --output text); ni=${ni:-READ_FAILED}
    [[ "$nc" == 0 && "$ni" == 0 ]] && break
    (( i == 60 )) && die "nodeclaims=$nc karpenter_instances=$ni after 15 min (H6: no destroy)"
    sleep 15
  done
  echo "nodeclaims: $nc  karpenter_instances: $ni"
  bi=$(A ec2 describe-instances --filters Name=tag:zero-drift.io/role,Values=baseline Name=instance-state-name,Values=pending,running,stopping,stopped,shutting-down --query 'length(Reservations[].Instances[])' --output text); bi=${bi:-READ_FAILED}
  [[ "$bi" == 0 ]] || die "baseline instances: $bi"
  echo "baseline_instances: 0"
  K delete ec2nodeclass batch --ignore-not-found --timeout=300s >/dev/null 2>&1 || die "ec2nodeclass delete"
  cascade_delete zdr-batch 300s
  mark batch_gone; }
step 5 && { guard 300 5; reach; echo "== 5 Kyverno"
  unsync zdr-root
  cascade_delete zdr-kyverno-policies 300s; cascade_delete zdr-kyverno 300s
  sleep 60
  w=$(count_or_fail bash -c 'kubectl --context zdr-eks get validatingwebhookconfigurations,mutatingwebhookconfigurations -o name </dev/null | grep -i kyverno')
  [[ "$w" == READ_FAILED ]] && { K get validatingwebhookconfigurations -o name >/dev/null 2>&1 && w=0 || die "webhook read failed"; }
  echo "webhook kyverno after app delete: $w"
  if [[ "$w" != 0 ]]; then
    mark "g2_orphan_webhooks_$w"
    K delete validatingwebhookconfigurations,mutatingwebhookconfigurations -l webhook.kyverno.io/managed-by=kyverno >/dev/null 2>&1 || die "webhook delete by label"
    w=$(K get validatingwebhookconfigurations,mutatingwebhookconfigurations -o name 2>/dev/null | grep -ci kyverno); echo "webhook kyverno after label delete: $w"
    [[ "$w" == 0 ]] || die "kyverno webhooks left: $w"
  fi
  mark kyverno_gone; }
step 6 && { guard 600 6; reach; echo "== 6 other apps, root, Argo CD"
  unsync zdr-root
  for a in zdr-opencost zdr-prometheus zdr-karpenter zdr-keda zdr-rgd zdr-kro-rbac zdr-kro zdr-tenants zdr-providerconfig zdr-providers zdr-crossplane; do
    cascade_delete "$a" 300s
  done
  K -n argocd delete app zdr-root --timeout=120s >/dev/null 2>&1 || true
  left=$(count_or_fail K -n argocd get app -o name); echo "argocd apps left: $left"
  [[ "$left" == 0 ]] || die "apps left: $left"
  if [[ -f "$D/argocd-install-v3.5.7.yaml" ]]; then
    K delete -n argocd -f "$D/argocd-install-v3.5.7.yaml" --ignore-not-found --timeout=300s >/dev/null 2>&1 || echo "WARN  argocd manifest delete returned non-zero"
  else echo "WARN  no argocd manifest in $D: namespace delete only (cluster objects go with the cluster)"; fi
  K delete namespace argocd --ignore-not-found --timeout=300s >/dev/null 2>&1 || echo "WARN  argocd namespace delete timed out"
  echo "OK    Argo CD removed"
  mark incluster_done; }
step 7 && { guard 1200 7; echo "== 7 terraform destroy"
  cd infra/terraform || die "cd terraform"
  timeout 600 terraform plan -destroy -var-file=run.tfvars -var bootstrap_cluster_admin=true -var enable_drift_lab=true -var enable_recovery_lab=true -input=false -no-color -out=d.tfplan </dev/null > "$D/destroy-plan.log" 2>&1 || die "plan -destroy (see destroy-plan.log)"
  p=$(grep -E '^Plan:' "$D/destroy-plan.log" | tail -1); echo "$p"
  [[ "$p" =~ ^Plan:\ 0\ to\ add,\ 0\ to\ change,\ [0-9]+\ to\ destroy ]] || die "unexpected plan shape"
  mark destroy_start
  timeout 2400 terraform apply -input=false -no-color d.tfplan </dev/null > "$D/destroy.log" 2>&1; rc=$?
  rm -f d.tfplan
  mark "destroy_end rc=$rc"
  grep -E '^Apply complete' "$D/destroy.log" | tail -1
  (( rc == 0 )) || die "terraform apply destroy rc=$rc (see destroy.log)"
  echo "state: $(terraform state list 2>/dev/null | grep -c .)"
  cd "$R"; }
step 8 && { guard 300 8; echo "== 8 inventory"
  inv="$D/inventory-down-$(date -u +%Y%m%dT%H%M%SZ).log"   # one file per run: a later delayed inventory keeps the first
  (cd infra/terraform && timeout 600 ./scripts/inventory.sh </dev/null > "$inv" 2>&1)
  grep -E 'RESULT|LEFT|ERROR|p8_|rds_|secrets' "$inv"
  grep -q 'RESULT: CLEAN' "$inv" || die "inventory is not CLEAN (see $(basename "$inv")): tell Claude, do not leave it"
  mark inventory_done; }
exit 0
