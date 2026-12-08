#!/usr/bin/env bash
# Offline end-to-end test of experiments/run_trial.sh (review of PR #133: no test ran the runner, and three
# blocking bugs got through). No AWS and no cluster: the runner is copied into a throw-away git repository whose
# "origin" is a local bare repo. Stub kubectl mirrors origin/main: a request exists while its file is on main,
# and Argo CD reports the head of main as synced. Stub aws, curl and the helper scripts answer each case.
# Run from the repository root: bash tests/experiments/run_trial_offline.sh
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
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
stub() { printf '#!/usr/bin/env bash\n%s\n' "$2" > "$REPO/$1"; chmod +x "$REPO/$1"; }
stub gitops/check.sh 'exit 0'
stub gitops/tests/batch-suite.sh 'echo "visible=0 inflight=0"'
stub infra/p4-window/window.sh 'echo "p4 $*" >> "$STATE/calls"; [[ "$1" == probe ]] && { [[ "${CASE:-}" == slowprobe ]] && sleep 2 && echo "RESULT: FAIL" || echo "RESULT: PASS"; }; exit 0'
stub infra/p6-window/window.sh 'echo "p6 $*" >> "$STATE/calls"; exit 0'
stub infra/p8-window/drift-lab.sh 'echo "drift-lab-declared: Synced=True Ready=True"'
stub tests/isolation/run.sh 'echo "{\"summary\":{\"pass\":3,\"fail\":0}}" > "$OUT"; exit 0'
# observe.sh: prints its start line, waits for the mutation file, writes the result of the case.
stub experiments/drift/observe.sh 'm=$1; shift; while (( $# )); do case "$1" in --out) out=$2; shift 2;; *) shift;; esac; done
mkdir -p "$out"; echo "observe: $m polling every 5s"
for i in $(seq 1 50); do [[ -s "$out/mutation-$m.json" ]] && break; sleep 0.2; done
t0=$(date -u +%Y-%m-%dT%H:%M:%S.000Z); e=$(date -u -d "+40 sec" +%Y-%m-%dT%H:%M:%S.000Z)
printf "{\"t0_utc\":\"%s\",\"end_utc\":\"%s\",\"outcome\":\"%s\",\"repeat_corrections\":0,\"detection_s\":3}\n" "$t0" "$e" "${H4_OUTCOME:-CORRECTED}" > "$out/result-$m.json"'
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
onmain() { git -C "$ORIGIN" ls-tree --name-only main gitops/requests/ 2>/dev/null | grep -E "$1"; }
case "$a" in
  *"get nodeclaims -o name"*) [[ "${CASE:-}" == nc_readfail ]] && exit 1; exit 0 ;;
  *"get ragsandbox -A -o name"*) onmain -- '-h1-' | sed 's#.*/#ragsandbox/#'; exit 0 ;;
  *"get batchtrainingjob -A -o name"*) onmain -- '-h2-' | sed 's#.*/#btj/#'; exit 0 ;;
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
  *"get node node-1 -o jsonpath={.metadata.labels"*) printf 'spot m6i.large'; exit 0 ;;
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

# Run one trial. Sets RC, OUT, BUN (the bundle directory), MAN (its manifest, or empty).
trial() {
  : > "$STATE/calls"
  OUT="$(cd "$REPO" && timeout 120 bash experiments/run_trial.sh "$@" 2>&1)"; RC=$?
  BUN="$(ls -dt "$REPO/experiments/runs/offline-test/"*/ 2>/dev/null | head -1)"; BUN="${BUN%/}"
  MAN=""; [[ -f "$BUN/manifest.json" ]] && MAN="$BUN/manifest.json"
}
mf()   { jq -r "$1" < "$MAN" | tr -d '\r'; }
reqs() { git -C "$ORIGIN" ls-tree --name-only main gitops/requests/ | grep -c 'yaml$'; }

# 1. suite on an empty cluster: inventory counts 0, not "0\n0" (review B1).
trial suite 1 /dev/null
if [[ $RC == 0 && -n "$MAN" && "$(jq -r .ragsandboxes < "$BUN/inventory-before.json")" == 0 && "$(mf .result_status)" == PASS ]]; then
  ok "suite: inventory 0 on an empty cluster, bundle PASS"; else bad "suite: rc=$RC $(tail -3 <<< "$OUT")"; fi

# 2. a failed read is READ_FAILED, never 0 (review B1).
CASE=nc_readfail trial suite 2 /dev/null
[[ $RC == 0 && "$(jq -r .nodeclaims < "$BUN/inventory-before.json")" == READ_FAILED ]] && ok "inventory: failed read is READ_FAILED" || bad "inventory read fail: rc=$RC"

# 3. H1 end to end: request pushed, Argo t0, ready, probe, request removed, P4 cleanup.
trial h1 1
if [[ $RC == 0 && -n "$MAN" && "$(mf .result_status)" == PASS && "$(mf .t0_source)" == argocd_api_read && "$(reqs)" == 0 ]] \
   && grep -q "p4 cleanup tenant-a h1-001" "$STATE/calls"; then ok "H1: PASS, request removed from main, cleanup ran"
else bad "H1: rc=$RC status=$( [[ -n $MAN ]] && mf .result_status) reqs=$(reqs) $(tail -3 <<< "$OUT")"; fi

# 4. H2 end to end: node read without newline (B2), node gone seen (B3), scale-down timed and checked.
trial h2 2
if [[ $RC == 0 && -n "$MAN" && "$(mf .result_status)" == PASS && "$(mf .capacity_type)" == spot \
      && "$(mf .result.acceptance_checks.scale_down)" == PASS && "$(mf '.result.metrics.scale_down_s')" != null && "$(reqs)" == 0 ]] \
   && grep -q "p6 cleanup tenant-b h2-002" "$STATE/calls"; then ok "H2: PASS, capacity read, scale-down seen, request removed"
else bad "H2: rc=$RC status=$( [[ -n $MAN ]] && mf .result_status) sd=$( [[ -n $MAN ]] && mf .result.acceptance_checks.scale_down) $(tail -4 <<< "$OUT")"; fi

# 5. H4 CORRECTED -> PASS; READ_FAILED -> EXCLUDED EVIDENCE_PIPELINE_FAILURE (review H8).
trial h4 3 M3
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

echo "run_trial_offline: $pass passed, $fail failed"
(( fail == 0 ))
