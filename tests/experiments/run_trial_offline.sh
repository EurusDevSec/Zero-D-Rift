#!/usr/bin/env bash
# Offline end-to-end test of experiments/run_trial.sh (review of PR #133: no test ran the runner, and three
# blocking bugs got through). No AWS and no cluster: the runner is copied into a throw-away git repository whose
# "origin" is a local bare repo. Stub kubectl mirrors origin/main: a request exists while its file is on main,
# and Argo CD reports the head of main as synced. Stub aws, curl and the helper scripts answer each case.
# Run from the repository root: bash tests/experiments/run_trial_offline.sh (KEEP_T=1 keeps the temp folder)
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
T="$(mktemp -d)"; trap '[[ -n "${KEEP_T:-}" ]] || rm -rf "$T"' EXIT
pass=0; fail=0
ok()  { echo "PASS  $1"; pass=$((pass + 1)); }
bad() { echo "FAIL  $1"; fail=$((fail + 1)); }
export ORIGIN="$T/origin.git" REPO="$T/repo" HOME="$T/home" STATE="$T/state"
# git.exe in the stubs runs with MSYS_NO_PATHCONV=1 (exported by the runner): give it a mixed path.
ORIGIN="$(cygpath -m "$ORIGIN" 2>/dev/null || echo "$ORIGIN")"
mkdir -p "$REPO" "$HOME" "$STATE" "$T/bin"

# --- throw-away repository with the real runner and stub helpers ------------------------------------------
mkdir -p "$REPO/experiments" "$REPO/gitops/requests" "$REPO/gitops/platform/rgd" "$REPO/gitops/tests" \
         "$REPO/infra/p4-window" "$REPO/infra/p6-window" "$REPO/infra/p8-window" "$REPO/tests/isolation"
cp "$ROOT/experiments/run_trial.sh" "$REPO/experiments/"
cp -r "$ROOT/experiments/lib" "$REPO/experiments/lib"; rm -rf "$REPO/experiments/lib/__pycache__"
mkdir -p "$REPO/experiments/drift" "$REPO/experiments/recovery"
printf '# image: ghcr.io/x/rag-sandbox@sha256:%064d\n' 1 > "$REPO/gitops/platform/rgd/rag-sandbox.yaml"
printf '# image: ghcr.io/x/batch-training@sha256:%064d\n' 2 > "$REPO/gitops/platform/rgd/batch-training-job.yaml"
touch "$REPO/gitops/requests/.keep"
# The shared docs-qa sandbox is on main, as in the real repository: preflight must allow it (§4.1 allowlist).
printf 'apiVersion: kro.run/v1alpha1\nkind: RAGSandbox\nmetadata:\n  name: docs-qa\n  namespace: tenant-a\n' > "$REPO/gitops/requests/tenant-a-docs-qa.yaml"
# One pinned chart and one provider package, for the §8 Source fields.
mkdir -p "$REPO/gitops/platform/apps" "$REPO/gitops/platform/providers"
printf 'spec:\n  source:\n    chart: keda\n    targetRevision: 2.21.1\n' > "$REPO/gitops/platform/apps/50-keda.yaml"
printf 'spec:\n  package: xpkg.example/x/provider-aws-s3@sha256:%064d\n' 3 > "$REPO/gitops/platform/providers/providers.yaml"
stub() { printf '#!/usr/bin/env bash\n%s\n' "$2" > "$REPO/$1"; chmod +x "$REPO/$1"; }
# The real check.sh hands /c/... paths to Windows Python and fails when MSYS_NO_PATHCONV is set (pilot 09/12, F2).
stub gitops/check.sh '[[ -n "${MSYS_NO_PATHCONV:-}" ]] && { echo "FAIL  python got a /c/ path"; exit 1; }; [[ "${CASE:-}" == check_fail ]] && exit 1; exit 0'
stub gitops/tests/batch-suite.sh '[[ "${CASE:-}" == queue_busy ]] && echo "visible=2 inflight=0" || echo "visible=0 inflight=0"'
stub infra/p4-window/window.sh 'echo "p4 $*" >> "$STATE/calls"; [[ "$1" == probe ]] && { [[ "${CASE:-}" == slowprobe ]] && sleep 2 && echo "RESULT: FAIL" || echo "RESULT: PASS"; }; exit 0'
stub infra/p6-window/window.sh 'echo "p6 $*" >> "$STATE/calls"; exit 0'
stub infra/p8-window/drift-lab.sh 'echo "drift-lab: Ready=True Synced=True"
[[ "${CASE:-}" == drift_dirty ]] && echo "drift-lab-declared: Synced=False Ready=True" || echo "drift-lab-declared: Synced=True Ready=True"'
# suite_secret: the suite output carries the synthetic marker secret (THREAT_MODEL T12).
stub tests/isolation/run.sh 'echo "$RUN_ID" > "$STATE/suite_run_id"; if [[ "${CASE:-}" == suite_secret ]]; then echo "{\"summary\":{\"pass\":3},\"note\":\"ZDR-SYNTHETIC-SECRET-0123456789abcdef\"}" > "$OUT"
else echo "{\"summary\":{\"pass\":3,\"fail\":0}}" > "$OUT"; fi; exit 0'
# observe.sh: prints its start line, waits for the mutation file, writes the result of the case.
stub experiments/drift/observe.sh 'm=$1; shift; while (( $# )); do case "$1" in --out) out=$2; shift 2;; *) shift;; esac; done
mkdir -p "$out"; echo "observe: $m polling every 5s"
for i in $(seq 1 50); do [[ -s "$out/mutation-$m.json" ]] && break; sleep 0.2; done
t0=$(date -u +%Y-%m-%dT%H:%M:%S.000Z); e=$(date -u -d "+40 sec" +%Y-%m-%dT%H:%M:%S.000Z); dt=$(date -u -d "+3 sec" +%Y-%m-%dT%H:%M:%S.000Z)
printf "{\"t0_utc\":\"%s\",\"end_utc\":\"%s\",\"outcome\":\"%s\",\"repeat_corrections\":0,\"detection_s\":3,\"detection_utc\":\"%s\",\"detection_source\":\"poll\"}\n" "$t0" "$e" "${H4_OUTCOME:-CORRECTED}" "$dt" > "$out/result-$m.json"'
stub experiments/drift/mutate.sh 'm=$1; shift; while (( $# )); do case "$1" in --out) out=$2; shift 2;; *) shift;; esac; done
mkdir -p "$out"; echo "{\"outcome\":\"ok\"}" > "$out/mutation-$m.json"'
# recover.sh trial: the owner declined, so there is no incident event (review H7).
stub experiments/recovery/recover.sh '[[ "$1" == trial ]] && { mkdir -p "$OUT/$2"; echo "{\"event\":\"declined\",\"utc\":\"2026-12-08T00:00:00Z\"}" > "$OUT/$2/events.jsonl"; }; exit 0'
git init -q --bare "$ORIGIN"
( cd "$REPO" && git init -q -b main && git config core.autocrlf false && git config user.email t@t && git config user.name t \
  && git add -A && git commit -q -m init && git remote add origin "$ORIGIN" && git push -q origin main && git fetch -q origin ) \
  || { echo "setup failed"; exit 1; }
git -C "$ORIGIN" config user.email t@t; git config --global --get user.email >/dev/null 2>&1 || export GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_EMAIL=t@t GIT_AUTHOR_NAME=t GIT_COMMITTER_NAME=t

# --- stub CLIs ----------------------------------------------------------------------------------------------
cat > "$T/bin/curl" <<'EOF'
#!/usr/bin/env bash
echo "HTTP/1.1 200 OK"; echo "Date: $(date -u '+%a, %d %b %Y %H:%M:%S GMT')"
EOF
cat > "$T/bin/kubectl" <<'EOF'
#!/usr/bin/env bash
# The cluster mirrors origin/main: a request exists while its file is on main.
a="$*"; echo "kubectl $a" >> "$STATE/calls"
onmain() { [[ "$1" == -- ]] && shift; git -C "$ORIGIN" ls-tree --name-only main gitops/requests/ 2>/dev/null | grep -E -- "$1"; }
case "$a" in
  *"get nodeclaims -o name"*) [[ "${CASE:-}" == nc_readfail ]] && exit 1; exit 0 ;;
  # Every RAGSandbox on main (the shared docs-qa one included), as kubectl names them: kind/name.
  *"get ragsandbox -A -o name"*) onmain -- '\.yaml$' | grep -v -- '-h2-' | sed 's#.*/tenant-[ab]-##; s#\.yaml$##; s#^#ragsandbox.kro.run/#'; exit 0 ;;
  *"get batchtrainingjob -A -o name"*) onmain -- '-h2-' | sed 's#.*/tenant-[ab]-##; s#\.yaml$##; s#^#batchtrainingjob.kro.run/#'; exit 0 ;;
  *"version -o json"*) printf '{"serverVersion":{"gitVersion":"v1.33.5-eks-1a2b3c4"}}'; exit 0 ;;
  *"get pods -o jsonpath={range"*) printf 'rag-h1-001-x1 node-1\n'; exit 0 ;;
  *"get node node-1 -o jsonpath={.metadata.labels.topology"*) printf 'us-east-1b'; exit 0 ;;
  *"-n argocd annotate"*) exit 0 ;;
  *"-n argocd get app zdr-requests -o json"*)
    [[ "${CASE:-}" == argo_fail ]] && exit 1
    printf '{"status":{"sync":{"revision":"%s"},"reconciledAt":"2026-12-08T00:00:00Z","history":[]}}' "$(git -C "$ORIGIN" rev-parse main)"; exit 0 ;;
esac
ns=""; [[ "$a" =~ -n\ (tenant-[ab]) ]] && ns="${BASH_REMATCH[1]}"
case "$a" in
  *"get ragsandbox "*"--ignore-not-found"*|*"get batchtrainingjob "*"--ignore-not-found"*)
    n="$(sed -E 's/.*get [a-z]+ ([a-z0-9-]+).*/\1/' <<< "$a")"; onmain -- "$ns-$n.yaml" >/dev/null && echo "x/$n"; exit 0 ;;
  *"get scaledjob "*"--ignore-not-found"*) exit 0 ;;
  *"get ragsandbox "*"-o name"*) n="$(sed -E 's/.*get ragsandbox ([a-z0-9-]+).*/\1/' <<< "$a")"; onmain -- "$ns-$n.yaml" >/dev/null && { echo "x/$n"; exit 0; }; echo "NotFound" >&2; exit 1 ;;
  *"get ragsandbox "*"status.state"*) printf ACTIVE; exit 0 ;;
  *"get deploy "*) printf 1; exit 0 ;;
  *"get nodeclaims -o json"*) printf '{"items":[{"metadata":{"name":"nc1","creationTimestamp":"2026-12-08T00:00:00Z"},"status":{"providerID":"aws:///zone/i-0abc123"}}]}'; exit 0 ;;
  *"get jobs -l"*"-o name"*) echo "job.batch/j1"; exit 0 ;;
  *"get pods -l app.kubernetes.io/name=batch-train"*"jsonpath"*) printf node-1; exit 0 ;;   # no final newline (review B2)
  *"get node node-1 -o jsonpath={.metadata.labels"*) printf 'spot m6i.large us-east-1a'; exit 0 ;;
  *"get node node-1 -o jsonpath={.spec.providerID}"*) printf 'aws:///zone/i-0abc123'; exit 0 ;;
  *"get node node-1 --ignore-not-found"*) [[ "${CASE:-}" == node_readfail ]] && exit 1; exit 0 ;;   # gone (review B3)
  *"get jobs -l"*"conditions"*) printf 'Complete '; exit 0 ;;
  *"get jobs -l"*"completionTime"*) date -u -d "+3 sec" +%Y-%m-%dT%H:%M:%SZ | tr -d '\n'; exit 0 ;;
  *"get pods -l batch.zero-drift.io/request="*) exit 0 ;;
esac
exit 0
EOF
cat > "$T/bin/aws" <<'EOF'
#!/usr/bin/env bash
a="$*"; echo "aws $a" >> "$STATE/calls"
case "$a" in
  *"ec2 describe-instances --filters"*) echo 0 ;;
  *"ec2 describe-instances --instance-ids"*) echo terminated ;;
  *"s3api list-objects-v2"*)
    t=$(date -u -d "+2 sec" +%Y-%m-%dT%H:%M:%S.000Z)
    printf '{"Contents":[{"Key":"%sTRAINING_STARTED","LastModified":"%s"},{"Key":"%sSUCCEEDED","LastModified":"%s"},{"Key":"%sMESSAGE_DELETED","LastModified":"%s"},{"Key":"%sartifact/model.bin","LastModified":"%s"}]}' \
      "${a##*--prefix }" "$t" "${a##*--prefix }" "$t" "${a##*--prefix }" "$t" "${a##*--prefix }" "$t" | sed -E 's/ --output json//g' ;;
esac
exit 0
EOF
chmod +x "$T/bin/"*
export PATH="$T/bin:$PATH" AWS_PROFILE=zdr-tf AWS_REGION=us-east-1 RUN_ID=P8-L3-20261208-01 \
       EXPIRES_AT="$(date -u -d '+2 hour' +%Y-%m-%dT%H:%M:%SZ)" CAMPAIGN=offline-test POSITION=1

# Control file of the suite: the enforced suite takes its RUN_ID from it (pilot 09/12, F1).
mp() { cygpath -m "$1" 2>/dev/null || echo "$1"; }
CTL="$(mp "$T/control.json")"
printf '{"run_id":"%s-suite-control","mode":"eks","net_phase":"control"}\n' "$RUN_ID" > "$CTL"
# Run one trial. Sets RC, OUT, BUN (the bundle directory), MAN (its manifest, or empty).
trial() {
  : > "$STATE/calls"
  OUT="$(cd "$REPO" && timeout 120 bash experiments/run_trial.sh "$@" 2>&1)"; RC=$?
  BUN="$(ls -dt "$REPO/experiments/runs/$CAMPAIGN/"*/ 2>/dev/null | head -1)"; BUN="${BUN%/}"
  MAN=""; [[ -f "$BUN/manifest.json" ]] && MAN="$BUN/manifest.json"
}
mf()   { jq -r "$1" < "$MAN" | tr -d '\r'; }
reqs() { git -C "$ORIGIN" ls-tree --name-only main gitops/requests/ | grep -cE -- '-h[12]-[0-9]{3}\.yaml$'; }

# 1. suite with only the shared docs-qa sandbox: trial count 0, not "0\n0" (review B1).
trial suite 1 "$CTL"
if [[ $RC == 0 && -n "$MAN" && "$(jq -r .trial_ragsandboxes < "$BUN/inventory-before.json")" == 0 \
      && "$(jq -r .ragsandboxes < "$BUN/inventory-before.json")" == 1 && "$(mf .result_status)" == PASS ]]; then
  ok "suite: trial count 0 next to the shared docs-qa sandbox, bundle PASS"; else bad "suite: rc=$RC $(tail -3 <<< "$OUT")"; fi

# 2. a failed read is READ_FAILED, never 0 (review B1).
CASE=nc_readfail trial suite 2 "$CTL"
[[ $RC == 0 && "$(jq -r .nodeclaims < "$BUN/inventory-before.json")" == READ_FAILED ]] && ok "inventory: failed read is READ_FAILED" || bad "inventory read fail: rc=$RC"

# 3. H1 end to end: request pushed, Argo t0, ready, probe, request removed, P4 cleanup.
trial h1 1
if [[ $RC == 0 && -n "$MAN" && "$(mf .result_status)" == PASS && "$(mf .t0_source)" == argocd_api_read && "$(reqs)" == 0 ]] \
   && grep -q "p4 cleanup tenant-a h1-001" "$STATE/calls"; then ok "H1: PASS, request removed from main, cleanup ran"
else bad "H1: rc=$RC status=$( [[ -n $MAN ]] && mf .result_status) reqs=$(reqs) $(tail -3 <<< "$OUT")"; fi
H1MAN="$MAN"

# 4. H2 end to end: node read without newline (B2), node gone seen (B3), scale-down timed and checked.
trial h2 2
H2MAN="$MAN"
if [[ $RC == 0 && -n "$MAN" && "$(mf .result_status)" == PASS && "$(mf .capacity_type)" == spot \
      && "$(mf .result.acceptance_checks.scale_down)" == PASS && "$(mf '.result.metrics.scale_down_s')" != null && "$(reqs)" == 0 ]] \
   && grep -q "p6 cleanup tenant-b h2-002" "$STATE/calls"; then ok "H2: PASS, capacity read, scale-down seen, request removed"
else bad "H2: rc=$RC status=$( [[ -n $MAN ]] && mf .result_status) sd=$( [[ -n $MAN ]] && mf .result.acceptance_checks.scale_down) $(tail -4 <<< "$OUT")"; fi

# 5. H4 CORRECTED -> PASS; READ_FAILED -> EXCLUDED EVIDENCE_PIPELINE_FAILURE (review H8).
trial h4 3 M3
H4MAN="$MAN"
[[ $RC == 0 && "$(mf .result_status)" == PASS ]] && ok "H4: CORRECTED is PASS" || bad "H4 corrected: rc=$RC $(tail -3 <<< "$OUT")"
OFFICIAL=1 H4_OUTCOME=READ_FAILED trial h4 4 M3
[[ $RC == 0 && "$(mf .exclusion_reason_code)" == EVIDENCE_PIPELINE_FAILURE ]] && ok "H4: READ_FAILED is excluded (EVIDENCE_PIPELINE_FAILURE)" || bad "H4 read failed: rc=$RC"

# 6. H4 official with M2 stops, and the exit trap keeps the run as SAFETY_ABORT_BEFORE_T0 (review H9, H6).
OFFICIAL=1 trial h4 5 M2
[[ $RC != 0 && -n "$MAN" && "$(mf .result_status)" == SAFETY_ABORT && "$(mf .exclusion_reason_code)" == SAFETY_ABORT_BEFORE_T0 ]] \
  && ok "H4 official M2 refused, run kept as SAFETY_ABORT_BEFORE_T0" || bad "H4 official M2: rc=$RC man=$MAN $(tail -3 <<< "$OUT")"

# 7. H6 without an incident: no invented t0 (review H7).
OFFICIAL=1 trial h6 6
[[ -n "$MAN" && "$(mf .timestamps.t0_utc)" == null && "$(mf .exclusion_reason_code)" == SAFETY_ABORT_BEFORE_T0 ]] \
  && ok "H6: no incident means no t0 (SAFETY_ABORT_BEFORE_T0)" || bad "H6: rc=$RC $(tail -3 <<< "$OUT")"

# 8. H1 killed after the push: the trap removes the request and keeps the run (review H6).
: > "$STATE/calls"
( cd "$REPO" && OFFICIAL=1 CASE=slowprobe exec bash experiments/run_trial.sh h1 7 ) > "$T/kill.log" 2>&1 &
pid=$!
for i in $(seq 1 60); do grep -q "p4 probe" "$STATE/calls" 2>/dev/null && break; sleep 0.5; done
kill -TERM "$pid" 2>/dev/null; wait "$pid"; RC=$?
BUN="$(ls -dt "$REPO/experiments/runs/offline-test/"*/ | head -1)"; BUN="${BUN%/}"; MAN=""; [[ -f "$BUN/manifest.json" ]] && MAN="$BUN/manifest.json"
[[ $RC != 0 && -n "$MAN" && "$(mf .result_status)" == FAILED_UNKNOWN && "$(mf .exclusion_reason_code)" == EVIDENCE_PIPELINE_FAILURE && "$(reqs)" == 0 ]] \
  && ok "H1 killed after push: request removed, run kept as EVIDENCE_PIPELINE_FAILURE" \
  || bad "H1 kill: rc=$RC man=$MAN reqs=$(reqs) $(tail -3 "$T/kill.log")"

# 9. analysis accepts every bundle written above (none was dropped).
if (cd "$REPO" && python -I experiments/lib/trial.py analyze "$(cygpath -m "$REPO/experiments/runs/offline-test" 2>/dev/null || echo "$REPO/experiments/runs/offline-test")" "$(cygpath -m "$T/out" 2>/dev/null || echo "$T/out")") >/dev/null 2>&1; then
  ok "analyze accepts all bundles (no trial without a manifest)"; else bad "analyze refused the bundles"; fi

# --- before the pilot window (owner 08/12): §8 manifest, §4.2 preflight, T12 secret scan ---------------------
# Every logical field of EXPERIMENT_PLAN §8 is present (null allowed where it does not apply).
fields8() {
  python -I - "$(mp "$1")" <<'PY'
import json, sys
m = json.load(open(sys.argv[1], encoding="utf-8"))
need = {"": ["schema_version", "contract_version", "run_id", "campaign_id", "experiment_id", "hypothesis_ids", "trial_number",
             "data_class", "official", "inclusion_status", "exclusion_reason_code", "result_status", "preflight", "evidence", "cleanup"],
        "source": ["commit_sha", "git_dirty", "images", "charts", "providers"],
        "environment": ["account_alias", "region", "az", "cluster_alias", "tenant_alias", "kubernetes_version"],
        "workload": ["blueprint", "profile_id", "input_size", "input_sha256", "instance_type", "capacity_type", "storage",
                     "idle_window_seconds", "timeout_seconds"],
        "timestamps": ["preflight_utc", "t0_utc", "detected_utc", "ready_utc", "started_utc", "completed_utc", "scale_down_utc",
                       "recovery_utc", "end_utc", "teardown_complete_utc", "billing_observed_utc"],
        "result": ["duration_seconds", "acceptance_checks", "error_class", "error_code", "retry_count", "remediation_count",
                   "manual_interactions", "commands_count", "automated_actions_count", "wait_seconds"],
        "cost": ["variable_compute_usd_gross", "fixed_cost_usd_gross", "fixed_categories", "source", "billing_status",
                 "billing_observed_utc"],
        "evidence": ["files_sha256", "redaction"],
        "cleanup": ["retain_allowlist", "deleted", "post_teardown_inventory", "orphan_count"]}
miss = [f"{g}.{k}" if g else k for g, ks in need.items() for k in ks if k not in (m.get(g, {}) if g else m)]
print(" ".join(miss) or "none")
PY
}
for v in H1MAN H2MAN H4MAN; do
  miss="$(fields8 "${!v}" 2>&1 | tr -d '\r')"
  [[ "$miss" == none ]] && ok "§8: every field present in the ${v%MAN} manifest" || bad "§8 ${v%MAN}: missing $miss"
done
MAN="$H2MAN"
h=$(sha256sum "$(dirname "$MAN")/events.jsonl" | cut -d' ' -f1)
if [[ "$(mf .source.charts.keda)" == 2.21.1 && "$(mf '.source.providers["provider-aws-s3"]')" == "sha256:$(printf %064d 3)" \
      && "$(mf .environment.az)" == us-east-1a && "$(mf .environment.kubernetes_version)" == v1.33.5-eks-1a2b3c4 \
      && "$(mf .workload.input_sha256)" =~ ^[0-9a-f]{64}$ && "$(mf .timestamps.started_utc)" != null \
      && "$(mf .timestamps.completed_utc)" != null && "$(mf .timestamps.scale_down_utc)" != null \
      && "$(mf '.evidence.files_sha256["events.jsonl"]')" == "$h" && "$(mf .cleanup.orphan_count)" == 0 \
      && "$(mf '.cleanup.deleted | length')" == 2 && "$(mf .preflight.state_class)" == batch_optimized && "$(mf .preflight.result)" == PASS ]]; then
  ok "§8 H2: versions, AZ, input hash, times, evidence hashes, cleanup and preflight filled"
else bad "§8 H2 values: $(jq -c '{s:.source.charts, az:.environment.az, kv:.environment.kubernetes_version, c:.cleanup, p:.preflight}' < "$MAN")"; fi
MAN="$H1MAN"
[[ "$(mf .environment.az)" == us-east-1b && "$(mf .timestamps.ready_utc)" != null && "$(mf .preflight.state_class)" == cold_request \
   && "$(mf .preflight.checks.no_trial_ragsandbox)" == PASS ]] \
  && ok "§8 H1: AZ of the sandbox Pod, ready time; preflight PASS with the shared docs-qa sandbox present" \
  || bad "§8 H1 values: $(jq -c '{az:.environment.az, p:.preflight}' < "$MAN")"
MAN="$H4MAN"
[[ "$(mf .timestamps.detected_utc)" != null && "$(mf .result.remediation_count)" == 1 && "$(mf .preflight.state_class)" == drift_clean ]] \
  && ok "§8 H4: detected time and remediation count; preflight drift_clean" || bad "§8 H4 values: $(jq -c '{t:.timestamps, r:.result.remediation_count}' < "$MAN")"

# §4.2: a wrong state before t0 stops the trial, pushes nothing, and keeps the run as SAFETY_ABORT_BEFORE_T0.
before="$(git -C "$ORIGIN" rev-parse main)"
OFFICIAL=1 CASE=queue_busy trial h2 10
[[ $RC != 0 && -n "$MAN" && "$(mf .result_status)" == SAFETY_ABORT && "$(mf .exclusion_reason_code)" == SAFETY_ABORT_BEFORE_T0 \
   && "$(mf .preflight.checks.queue_empty)" == "FAIL:visible=2 inflight=0" && "$(git -C "$ORIGIN" rev-parse main)" == "$before" ]] \
  && ok "preflight: busy queue stops H2 before any push (SAFETY_ABORT_BEFORE_T0)" || bad "preflight queue: rc=$RC $(tail -2 <<< "$OUT")"
OFFICIAL=1 CASE=drift_dirty trial h4 11 M3
[[ $RC != 0 && -n "$MAN" && "$(mf .exclusion_reason_code)" == SAFETY_ABORT_BEFORE_T0 && "$(mf .timestamps.t0_utc)" == null \
   && "$(mf '.preflight.checks["drift-lab-declared_ready_synced"]')" == FAIL* && ! -e "$BUN/drift/mutation-M3.json" ]] \
  && ok "preflight: a drifted lab stops H4 before the mutation" || bad "preflight drift: rc=$RC $(tail -2 <<< "$OUT")"
OFFICIAL=1 CASE=nc_readfail trial h2 12
[[ $RC != 0 && "$(mf .preflight.checks.no_batch_nodeclaim)" == FAIL:READ_FAILED && "$(mf .exclusion_reason_code)" == SAFETY_ABORT_BEFORE_T0 ]] \
  && ok "preflight: a failed read is never a clean state" || bad "preflight read fail: rc=$RC"
# A trial request left on main (not yet pruned) breaks cold_request.
( cd "$T" && rm -rf left && git clone -q -b main "$ORIGIN" left && cd left && git config user.email t@t && git config user.name t \
  && printf 'kind: BatchTrainingJob\n' > gitops/requests/tenant-b-h2-099.yaml && git add -A && git commit -q -m left && git push -q origin HEAD:main ) > "$T/left.log" 2>&1
OFFICIAL=1 trial h1 13
[[ $RC != 0 && "$(mf .preflight.checks.no_trial_request_on_main)" == FAIL:1 && "$(mf .exclusion_reason_code)" == SAFETY_ABORT_BEFORE_T0 ]] \
  && ok "preflight: a trial request left on main stops H1 (cold_request)" || bad "preflight leftover: rc=$RC $(jq -c .preflight < "$MAN" 2>/dev/null)"
( cd "$T/left" && git rm -q gitops/requests/tenant-b-h2-099.yaml && git commit -q -m clean && git push -q origin HEAD:main ) > "$T/left.log" 2>&1

# --- pilot 09/12 findings --------------------------------------------------------------------------------------
# F1: the enforced suite ran with the RUN_ID of its control file (tests 1 and 2 above), not with the trial id.
[[ "$(tr -d '\r' < "$STATE/suite_run_id" 2>/dev/null)" == "$RUN_ID-suite" ]] \
  && ok "F1: suite runs with the control file's RUN_ID ($RUN_ID-suite)" || bad "F1: suite RUN_ID was '$(cat "$STATE/suite_run_id" 2>/dev/null)'"
printf '{"run_id":"P8-L3-20990101-01-suite-control"}\n' > "$T/other-control.json"; rm -f "$STATE/suite_run_id"
OFFICIAL=1 trial suite 15 "$(mp "$T/other-control.json")"
[[ $RC != 0 && -n "$MAN" && "$(mf .exclusion_reason_code)" == SAFETY_ABORT_BEFORE_T0 && ! -e "$STATE/suite_run_id" ]] \
  && ok "F1: a control file of another window stops the suite before t0" || bad "F1 other window: rc=$RC $(tail -2 <<< "$OUT")"
# F2: H1 (test 3) pushed through the stub check.sh that fails under MSYS_NO_PATHCONV, so the runner unset it.
[[ -n "$H1MAN" && "$(jq -r .result_status < "$H1MAN" | tr -d '\r')" == PASS ]] \
  && ok "F2: gitops/check.sh runs without MSYS_NO_PATHCONV (H1 pushed through it)" || bad "F2: H1 did not pass the request check"
# F3: a trial that stops before its push leaves no request file behind, and the next trial runs.
WTR="$HOME/zdr-p8-raw/requests-worktree"
before="$(git -C "$ORIGIN" rev-parse main)"
OFFICIAL=1 CASE=check_fail trial h1 17
left="$(git -C "$WTR" status --porcelain 2>/dev/null | tr -d '\r')"
[[ $RC != 0 && "$(mf .exclusion_reason_code)" == SAFETY_ABORT_BEFORE_T0 && -z "$left" && "$(git -C "$ORIGIN" rev-parse main)" == "$before" ]] \
  && ok "F3: a failed request check stops H1 before the push and leaves the worktree clean" || bad "F3 abort: rc=$RC left='$left'"
printf 'kind: RAGSandbox\n' > "$WTR/gitops/requests/tenant-a-h1-018.yaml"   # as after a kill -9 between write and push
trial h1 19
[[ $RC == 0 && "$(mf .result_status)" == PASS && "$OUT" == *"removed unpushed request file gitops/requests/tenant-a-h1-018.yaml"* ]] \
  && ok "F3: an unpushed request file left by a killed trial is removed, the next H1 passes" || bad "F3 next trial: rc=$RC $(tail -3 <<< "$OUT")"
touch "$WTR/gitops/stray.txt"
trial h1 21
[[ $RC != 0 && "$OUT" == *"request worktree is dirty"* ]] && ok "F3: any other change in the worktree still stops the trial" || bad "F3 other dirt: rc=$RC"
rm -f "$WTR/gitops/stray.txt"

# --- H5 runners and the manual baseline (after the pilot, before freeze; owner 08/12) -------------------------
# A sheet as the recorder closes it (BASELINE_INTERACTION_SHEET.md). Times are offsets in seconds from now.
sheet() { # FILE T0 NODE_READY JOB_CREATED STARTED COMPLETE IDLE_START IDLE_END T1 [extra action text]
  local f="$1"; shift; local t=() o; for o in "$@"; do [[ "$o" =~ ^-?[0-9]+$ ]] && t+=("$(date -u -d "$o sec" +%Y-%m-%dT%H:%M:%SZ)"); done
  { printf 'baseline_run_id: BL-BATCH-20261209T110000Z\ntenant: tenant-a\n'
    printf 'T0_utc: %s\nnode_ready_utc: %s\njob_created_utc: %s\ntraining_started_utc: %s\njob_complete_utc: %s\n' "${t[@]:0:5}"
    printf 'idle_start_utc: %s\nidle_end_utc: %s\nT1_utc: %s\n' "${t[@]:5:3}"
    printf 'markers: 5\ncheckpoints: 12\nqueue_after: 0 0\ninventory_after: 0 0\nresult: PASS\n\n'
    printf '| # | UTC | Bước | Lệnh | interactions | commands | automated actions | wait (s) | lỗi |\n|---:|---|---|---|---:|---:|---:|---:|---|\n'
    printf '| 1 | 11:00:01 | 1 | preflight, two reads | 2 | 3 | 0 | 0 | |\n'
    printf '| 2 | 11:01:00 | 2 | run-instances %s | 1 | 1 | 0 | 0 | |\n' "${@: -1}"
    printf '| 3 | 11:02:00 | 3 | wait node; a | b pipe | 1 | 2 | 0 | 600 | first wait timed out, ran again |\n'
    printf '| 4 | 11:40:00 | 6 | idle window | 0 | 0 | 0 | 1800 | |\n'; } > "$f"
}
SH="$(mp "$T/sheet-ok.md")"; sheet "$SH" 3 600 700 760 1300 1400 3200 3500 ""
CAMPAIGN=offline-h5 trial baseline_manual 1 batch "$SH"
BLMAN="$MAN"
if [[ $RC == 0 && -n "$MAN" && "$(mf .experiment_id)" == BASELINE_BATCH_MANUAL && "$(mf .result_status)" == PASS \
      && "$(mf .preflight.state_class)" == batch_baseline && "$(mf .preflight.checks.no_baseline_instance)" == PASS \
      && "$(mf .result.manual_interactions)" == 4 && "$(mf .result.commands_count)" == 6 && "$(mf .result.wait_seconds)" == 2400 \
      && "$(mf .errors_count)" == 1 && "$(mf .workload.blueprint)" == manual-baseline && "$(mf .tenant_alias)" == tenant-a \
      && "$(mf .run_id)" == zdr-bl-* && -s "$BUN/interactions.md" && "$(mf .timestamps.started_utc)" != null ]]; then
  ok "baseline_manual: closed sheet -> PASS bundle with counts read from the right (pipe in the action text)"
else bad "baseline_manual: rc=$RC $( [[ -n $MAN ]] && jq -c '{s:.result_status,c:.result.acceptance_checks,i:.result.manual_interactions,p:.preflight}' < "$MAN") $(tail -3 <<< "$OUT")"; fi
miss="$(fields8 "$BLMAN" 2>&1 | tr -d '\r')"
[[ "$miss" == none ]] && ok "§8: every field present in the manual baseline manifest" || bad "§8 baseline: missing $miss"
# Over a §5.4 stop rule after the start: a failed run, kept and included (not excluded).
sheet "$SH" 3 600 700 760 3500 3600 5400 7300 ""
CAMPAIGN=offline-h5 trial baseline_manual 2 batch "$SH"
[[ $RC == 0 && "$(mf .result_status)" == FAILED_ACCEPTANCE && "$(mf .inclusion_status)" == EXCLUDED \
   && "$(mf .result.acceptance_checks.workload_2700)" == FAIL:2800s\>2700s && "$(mf .result.acceptance_checks.teardown_1800)" == FAIL:1900s\>1800s ]] \
  && ok "baseline_manual: over the workload and teardown stops -> FAILED_ACCEPTANCE (§5.4)" \
  || bad "baseline stop rules: rc=$RC $(jq -c '.result.acceptance_checks' < "$MAN" 2>/dev/null)"
# The baseline started before the state check: not a trial.
sheet "$SH" -60 600 700 760 1300 1400 3200 3500 ""
OFFICIAL=1 CAMPAIGN=offline-h5 trial baseline_manual 3 batch "$SH"
[[ $RC == 0 && "$(mf .exclusion_reason_code)" == OPERATOR_PROTOCOL_VIOLATION ]] \
  && ok "baseline_manual: T0 before the preflight -> OPERATOR_PROTOCOL_VIOLATION" || bad "baseline early T0: rc=$RC $(mf .exclusion_reason_code 2>/dev/null)"
# An H5 baseline arm: the pair is recorded; two failed EC2 reads never make a MATCHED cost.
sheet "$SH" 3 600 700 760 1300 1400 3200 3500 ""
CAMPAIGN=offline-h5 trial baseline_manual 4 batch "$SH" pilot-9
[[ $RC == 0 && "$(mf .h5_pair_id)" == pilot-9 && "$(mf .cost_attribution)" == UNATTRIBUTED && "$(mf .result.metrics.h5_workload_s)" == 600 ]] \
  && ok "baseline_manual with PAIR: pair id, workload time, no MATCHED cost from failed reads" \
  || bad "baseline pair: rc=$RC $(jq -c '{p:.h5_pair_id, a:.cost_attribution, m:.result.metrics}' < "$MAN" 2>/dev/null) $(tail -3 <<< "$OUT")"
# The runner waits until the recorder closes the sheet.
sheet "$SH" 3 600 700 760 1300 1400 3200 3500 ""; sed -i 's/^result: PASS$/result:/' "$SH"
( sleep 4; sed -i 's/^result:$/result: PASS/' "$SH" ) &
s0=$(date +%s); CAMPAIGN=offline-h5 trial baseline_manual 5 batch "$SH"; s1=$(date +%s)
[[ $RC == 0 && "$(mf .result_status)" == PASS && $((s1 - s0)) -ge 4 ]] \
  && ok "baseline_manual: waits for the closed sheet before reading it" || bad "baseline wait: rc=$RC took $((s1 - s0))s"
# THREAT_MODEL T12 applies to the sheet too: an instance ID written in it quarantines the bundle.
sheet "$SH" 3 600 700 760 1300 1400 3200 3500 "i-0123456789abcdef0"
CAMPAIGN=offline-h5-leak trial baseline_manual 6 batch "$SH"
[[ $RC == 3 && -z "$MAN" && "$(ls "$BUN")" == QUARANTINED.json ]] \
  && ok "T12: an instance ID in the sheet quarantines the baseline bundle" || bad "baseline leak: rc=$RC files=$(ls "$BUN" 2>/dev/null | tr '\n' ' ')"
# H5 optimized arms: a planned arm is an H2 trial; a reserve arm serves H5 only (§15.3).
CAMPAIGN=offline-h5 trial h5_pair 22 p6 reserve
[[ $RC == 0 && "$(mf .experiment_id)" == H5_RESERVE_OPTIMIZED && "$(mf .h5_pair_kind)" == reserve && "$(mf .run_id)" == zdr-h5-* \
   && "$(mf .result_status)" == PASS && "$(mf .tenant_alias)" == tenant-b && "$(mf .result.metrics.h5_workload_s)" != null && "$(reqs)" == 0 ]] \
  && ok "h5_pair reserve: H5_RESERVE_OPTIMIZED, kind reserve, workload time, request removed" \
  || bad "h5_pair reserve: rc=$RC $( [[ -n $MAN ]] && jq -c '{e:.experiment_id,k:.h5_pair_kind,s:.result_status}' < "$MAN") $(tail -3 <<< "$OUT")"
CAMPAIGN=offline-h5 trial h5_pair 23 p1 planned
[[ $RC == 0 && "$(mf .experiment_id)" == H2_BATCH_READINESS && "$(mf .h5_pair_kind)" == planned && "$(mf .h5_pair_id)" == p1 ]] \
  && ok "h5_pair planned: one of the H2 trials, pair recorded" || bad "h5_pair planned: rc=$RC $(tail -3 <<< "$OUT")"
trial h5_pair 24 p1 spare
[[ $RC == 2 && "$OUT" == *"KIND planned or reserve"* ]] && ok "h5_pair: an unknown KIND is refused" || bad "h5_pair kind: rc=$RC"
if (cd "$REPO" && python -I experiments/lib/trial.py analyze "$(mp "$REPO/experiments/runs/offline-h5")" "$(mp "$T/out-h5")") >/dev/null 2>&1 \
   && [[ -s "$T/out-h5/chart_h5_pairs.svg" && "$(grep -c '^p6,' "$T/out-h5/pairs.csv")" == 1 ]]; then
  ok "analyze accepts the H5 and baseline bundles (cost folders inside bundles) and writes the charts"
else bad "analyze of the H5 bundles refused"; fi

# T12: every manifest proves the scanner sees a synthetic marker; a bundle holding a secret leaves the repository.
MAN="$H2MAN"
[[ "$(mf .evidence.redaction.marker_selftest)" == PASS && "$(mf .evidence.redaction.hits)" == 0 \
   && "$(mf '.evidence.redaction.secret_patterns | index("synthetic-marker")')" == 0 ]] \
  && ok "T12: manifest records the marker self-test PASS and 0 hits" || bad "T12 redaction record: $(jq -c .evidence.redaction < "$MAN")"
CAMPAIGN=offline-leak CASE=suite_secret trial suite 14 "$CTL"
q="$(ls -d "$HOME/zdr-p8-raw/$RUN_ID/"zdr-suite-*-014/quarantined-bundle 2>/dev/null | head -1)"
if [[ $RC == 3 && -z "$MAN" && "$(ls "$BUN")" == QUARANTINED.json && -s "$q/acceptance-suite.json" \
      && "$(jq -r '.kinds | index("synthetic-marker") != null' < "$BUN/QUARANTINED.json")" == true \
      && "$OUT" != *0123456789abcdef* ]] && ! grep -q 0123456789abcdef "$BUN/QUARANTINED.json"; then
  ok "T12: marker secret in a bundle -> exit 3, files moved to the raw folder, no value printed"
else bad "T12 leak: rc=$RC files=$(ls "$BUN" 2>/dev/null | tr '\n' ' ') q=$q $(tail -2 <<< "$OUT")"; fi
if ! (cd "$REPO" && python -I experiments/lib/trial.py analyze "$(mp "$REPO/experiments/runs/offline-leak")" "$(mp "$T/out-leak")") >/dev/null 2>&1; then
  ok "T12: analyze refuses while a quarantined run is not recorded"; else bad "analyze accepted a quarantined run"; fi

echo "run_trial_offline: $pass passed, $fail failed"
(( fail == 0 ))
