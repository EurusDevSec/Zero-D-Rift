#!/usr/bin/env bash
# P8 recovery-lab window helper (DRF-95, SPEC-P8 P8-T3, ADR-0011; runbook
# docs/runbooks/P8_RDS_RECOVERY.md). Host names, ARNs and the account ID stay in shell
# variables: they are never printed or written.
#   recovery-lab.sh apps      apply the workloads and prepare the source database
#   recovery-lab.sh status    Pods, source instance and leftovers, no IDs
#   recovery-lab.sh teardown  delete the secret and the namespace (before terraform
#                             destroy); refuses while a trial instance or snapshot exists
set -euo pipefail
export MSYS_NO_PATHCONV=1
jq() { command jq "$@" | tr -d '\015'; }
cd "$(dirname "$0")/../.."
SRC=zero-drift-recovery-source NS=zdr-recovery SECRET=zero-drift/recovery/app
K=(kubectl --context zdr-eks)
die() { echo "FAIL  $*"; exit 1; }
: "${AWS_PROFILE:?export AWS_PROFILE=zdr-tf first}"
: "${AWS_REGION:?export AWS_REGION=us-east-1 first}"
a() { timeout 60 aws "$@" </dev/null 2>/dev/null | tr -d '\015'; }

cmd_apps() {
    [[ "${RUN_ID:-}" =~ ^P[89]-L3-[0-9]{8}-[0-9]{2}$ ]] || die "export RUN_ID=P<8-9>-L3-YYYYMMDD-NN (window request)"
    [[ "${EXPIRES_AT:-}" =~ ^[0-9-]{10}T[0-9:]{8}Z$ ]] || die "export EXPIRES_AT=YYYY-MM-DDTHH:MM:SSZ"
    local image acct src host master
    image="$(tr -d '\015\012 ' < infra/p8-window/recovery-image.txt)"
    [[ "$image" =~ ^ghcr\.io/eurusdevsec/zero-d-rift/rag-sandbox@sha256:[0-9a-f]{64}$ ]] || die "recovery-image.txt holds no image digest"
    acct="$(a sts get-caller-identity --query Account --output text)" || die "caller identity: READ_FAILED"
    ROLE_PREFIX="arn:aws:iam::$acct:role/zero-drift-p8-recovery-" IMAGE="$image" RUN_ID="$RUN_ID" EXPIRES_AT="$EXPIRES_AT" python -I -c '
import os, re, sys
t = open(sys.argv[1], encoding="utf-8").read()
for k in ("ROLE_PREFIX", "IMAGE", "RUN_ID", "EXPIRES_AT"):
    t = t.replace("${" + k + "}", os.environ[k])
if re.search(r"\$\{[A-Z_]+\}", t):
    sys.exit("unsubstituted variable")
sys.stdout.buffer.write(t.encode())' infra/p8-window/recovery-lab.yaml.tmpl | "${K[@]}" apply -f - >/dev/null 2>&1 || die "render or kubectl apply failed (no detail: output can hold IDs)"
    "${K[@]}" -n $NS rollout status deploy/recovery-tools --timeout=3m >/dev/null 2>&1 || die "recovery-tools is not running"
    echo "OK    workloads applied, recovery-tools running"
    src="$(a rds describe-db-instances --db-instance-identifier $SRC --query 'DBInstances[0]' --output json)" || die "source instance: READ_FAILED"
    [[ "$(jq -r .DBInstanceStatus <<< "$src")" == available ]] || die "source instance is not available"
    host="$(jq -r .Endpoint.Address <<< "$src")"; master="$(jq -r .MasterUserSecret.SecretArn <<< "$src")"
    "${K[@]}" -n $NS exec deploy/recovery-tools -- env "MASTER_SECRET_ID=$master" python -m ragsandbox recovery init --host "$host" --instance $SRC \
        || die "recovery init failed"
    unset acct src host master
    echo "OK    source database prepared; next: experiments/recovery/recover.sh trial <TRIAL>"
}

left() { # trial instances + snapshots on AWS, or READ_FAILED
    local i s
    i="$(a rds describe-db-instances --query "length(DBInstances[?starts_with(DBInstanceIdentifier,'zero-drift-recovery-zdr-')])" --output text)" || { echo READ_FAILED; return; }
    s="$(a rds describe-db-snapshots --snapshot-type manual --query "length(DBSnapshots[?starts_with(DBSnapshotIdentifier,'zero-drift-recovery-')])" --output text)" || { echo READ_FAILED; return; }
    echo $(( i + s ))
}

cmd_status() {
    "${K[@]}" -n $NS get pods -o json 2>/dev/null | jq -r '.items[] | "pod \(.metadata.labels["app.kubernetes.io/name"]): ready=\([.status.containerStatuses[]?.ready] | all) restarts=\([.status.containerStatuses[]?.restartCount] | add)"' || echo "pods: READ_FAILED"
    echo "source instance: $(a rds describe-db-instances --db-instance-identifier $SRC --query 'DBInstances[0].DBInstanceStatus' --output text || echo READ_FAILED)"
    echo "trial instances + snapshots: $(left)"
}

cmd_teardown() {
    local n; n="$(left)"
    [[ "$n" == 0 ]] || die "trial instances or snapshots left: $n (run recover.sh cleanup <TRIAL>)"
    if [[ "$(a secretsmanager list-secrets --filters "Key=name,Values=$SECRET" --query 'length(SecretList)' --output text || echo READ_FAILED)" != 0 ]]; then
        a secretsmanager delete-secret --secret-id $SECRET --force-delete-without-recovery --query Name --output text >/dev/null || die "delete of the recovery secret failed"
    fi
    "${K[@]}" delete namespace $NS --ignore-not-found --wait=true --timeout=3m >/dev/null 2>&1 || die "namespace delete failed or timed out"
    echo "OK    secret and namespace deleted; terraform destroy removes the source instance and the roles"
}

case "${1:-}" in
    apps) cmd_apps ;; status) cmd_status ;; teardown) cmd_teardown ;;
    *) echo "usage: recovery-lab.sh apps|status|teardown"; exit 2 ;;
esac
