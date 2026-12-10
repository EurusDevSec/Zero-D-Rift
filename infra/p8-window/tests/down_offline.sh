#!/usr/bin/env bash
# Offline test for infra/p8-window/down.sh (input guards, MFA guard, step 3 request cleanup).
# No AWS and no cluster: the script is copied into a throw-away tree with stub lab/window scripts, and stub
# kubectl and aws play each case. A case fails if the script cleans the wrong set, deletes zdr-requests after a
# failed read, or takes a failed read as "gone".
# Run from the repository root: bash infra/p8-window/tests/down_offline.sh
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
pass=0; fail=0
ok()  { echo "PASS  $1"; pass=$((pass + 1)); }
bad() { echo "FAIL  $1"; fail=$((fail + 1)); }

# Throw-away repository tree: the real down.sh, stub helpers that only log their call.
mkdir -p "$T/repo/infra/p8-window" "$T/repo/infra/p4-window" "$T/repo/infra/p6-window" "$T/repo/infra/terraform/scripts" "$T/bin"
cp "$ROOT/infra/p8-window/down.sh" "$T/repo/infra/p8-window/down.sh"
for s in p8-window/drift-lab.sh p8-window/recovery-lab.sh; do printf '#!/usr/bin/env bash\necho "%s $*" >> "$CALLS"\n' "$s" > "$T/repo/infra/$s"; done
printf '#!/usr/bin/env bash\necho "p4 $*" >> "$CALLS"\n' > "$T/repo/infra/p4-window/window.sh"
printf '#!/usr/bin/env bash\necho "p6 $*" >> "$CALLS"\n' > "$T/repo/infra/p6-window/window.sh"

cat > "$T/bin/kubectl" <<'EOF'
#!/usr/bin/env bash
a="$*"; echo "kubectl $a" >> "$CALLS"
case "$a" in
  *"get namespace kube-system"*) [[ "$CASE" == unreachable ]] && exit 1; exit 0 ;;
  *"-n argocd get app zdr-requests"*)
    [[ "$CASE" == app_readfail ]] && exit 1
    [[ -f "$STATE/deleted" ]] || echo "application.argoproj.io/zdr-requests"; exit 0 ;;
  *"-n argocd delete app zdr-requests"*) touch "$STATE/deleted"; exit 0 ;;
  *"-n argocd"*) exit 0 ;;
  *"get ragsandbox -A -o jsonpath"*)
    [[ "$CASE" == rag_readfail ]] && { echo "Unable to connect to the server" >&2; exit 1; }
    [[ -f "$STATE/deleted" ]] || printf '%b' "${RAG_LIST:-}"; exit 0 ;;
  *"get batchtrainingjob -A -o jsonpath"*)
    [[ "$CASE" == batch_readfail ]] && { echo 'error: the server does not have a resource type "batchtrainingjob"' >&2; exit 1; }
    [[ -f "$STATE/deleted" ]] || printf '%b' "${BATCH_LIST:-}"; exit 0 ;;
  *"-o name"*) exit 0 ;;
esac
exit 0
EOF
cat > "$T/bin/aws" <<'EOF'
#!/usr/bin/env bash
echo "aws $*" >> "$CALLS"
case "$*" in
  *"s3api head-bucket"*)
    case "$CASE" in
      bucket403) echo "An error occurred (403) when calling the HeadBucket operation: Forbidden" >&2; exit 254 ;;
      bucket_left) exit 0 ;;
      *) echo "An error occurred (404) when calling the HeadBucket operation: Not Found" >&2; exit 254 ;;
    esac ;;
  *"secretsmanager list-secrets"*) echo 0 ;;
esac
exit 0
EOF
chmod +x "$T/bin/kubectl" "$T/bin/aws" "$T"/repo/infra/*/*.sh

# Run down.sh for one case. Args: case name, MFA seconds left, then down.sh args. Sets OUT, RC.
run() {
  local c="$1" left="$2"; shift 2
  local h="$T/home-$c"; [[ -n "${KEEP:-}" ]] || rm -rf "$h"; mkdir -p "$h/.aws/cli/cache" "$T/state-$c"
  python -I -c "import json,sys,datetime as d;json.dump({'Credentials':{'Expiration':(d.datetime.now(d.timezone.utc)+d.timedelta(seconds=int(sys.argv[2]))).strftime('%Y-%m-%dT%H:%M:%SZ')}},open(sys.argv[1],'w'))" \
    "$(cygpath -w "$h/.aws/cli/cache/s.json" 2>/dev/null || echo "$h/.aws/cli/cache/s.json")" "$left"
  : > "$T/calls-$c"
  OUT="$(HOME="$h" USERPROFILE="$(cygpath -w "$h" 2>/dev/null || echo "$h")" PATH="$T/bin:$PATH" CASE="$c" STATE="$T/state-$c" CALLS="$T/calls-$c" \
         RAG_LIST="${RAG_LIST:-}" BATCH_LIST="${BATCH_LIST:-}" RUN_ID="${RID-P8-L3-20261208-01}" EXPIRES_AT="${EXP-2026-12-08T16:00:00Z}" \
         bash "$T/repo/infra/p8-window/down.sh" "$@" 2>&1)"; RC=$?
  CALLED="$(cat "$T/calls-$c")"
  REQFILE="$h/zdr-p8-raw/P8-L3-20261208-01/requests.txt"
}
has()  { grep -qF -- "$2" <<<"$1"; }

# 1-4: input and MFA guards stop before any call.
RID="" run norid 3600 3 3;                 [[ $RC == 2 ]] && has "$OUT" "export RUN_ID" && [[ -z "$CALLED" ]] && ok "no RUN_ID stops" || bad "no RUN_ID: $OUT"
RID="P8-L2-20261208-01" run l2rid 3600 3 3; [[ $RC == 2 ]] && has "$OUT" "export RUN_ID" && [[ -z "$CALLED" ]] && ok "L2 run id stops" || bad "L2 run id: $OUT"
RID="P7-L3-20261208-01" run p7rid 3600 3 3; [[ $RC == 2 ]] && has "$OUT" "export RUN_ID" && [[ -z "$CALLED" ]] && ok "P7 window id stops" || bad "P7 window id: $OUT"
RID="P10-L3-20261210-01" run p10rid 3600 3 3; [[ $RC == 2 ]] && has "$OUT" "export RUN_ID" && [[ -z "$CALLED" ]] && ok "P10 window id stops" || bad "P10 window id: $OUT"
RID="P9-L3-2026121-01" run p9bad 3600 3 3; [[ $RC == 2 ]] && has "$OUT" "export RUN_ID" && [[ -z "$CALLED" ]] && ok "malformed P9 id stops" || bad "malformed P9 id: $OUT"
RID="P9-L3-20261210-01" run p9rid 1900 3 3; [[ $RC == 0 ]] && has "$OUT" "step 3 needs 1800s" && ok "P9 window id runs step 3" || bad "P9 window id: $OUT"
EXP="tomorrow" run badexp 3600 3 3;        [[ $RC == 2 ]] && has "$OUT" "export EXPIRES_AT" && [[ -z "$CALLED" ]] && ok "bad EXPIRES_AT stops" || bad "bad EXPIRES_AT: $OUT"
run badstep 3600 9;                        [[ $RC == 2 ]] && has "$OUT" "steps are 1..8" && ok "step 9 stops" || bad "step 9: $OUT"
run badorder 3600 5 3;                     [[ $RC == 2 ]] && has "$OUT" "steps are 1..8" && ok "from > to stops" || bad "from > to: $OUT"
run mfa 120 3 3;                           [[ $RC == 2 ]] && has "$OUT" "MFA" && [[ -z "$CALLED" ]] && ok "short MFA stops before any call" || bad "short MFA: $OUT"
run mfa1000 1000 3 3;                      [[ $RC == 2 ]] && has "$OUT" "step 3 needs 1800s" && [[ -z "$CALLED" ]] && ok "MFA 1000 s stops step 3 (15 min margin)" || bad "MFA 1000 s: $OUT"
run mfa1900 1900 3 3;                      [[ $RC == 0 ]] && has "$OUT" "step 3 needs 1800s" && ok "MFA 1900 s runs step 3" || bad "MFA 1900 s: $OUT"
run unreachable 3600 3 3;                  [[ $RC == 2 ]] && has "$OUT" "cannot reach the cluster" && ! has "$CALLED" "delete app" && ok "unreachable cluster stops" || bad "unreachable: $OUT"

# 5: RAG and batch requests are each cleaned with the right helper.
RAG_LIST='tenant-a docs-qa\ntenant-b docs-qa\n' BATCH_LIST='tenant-b smoke-1\n' run happy 3600 3 3
if [[ $RC == 0 ]] && has "$CALLED" "p4 cleanup tenant-a docs-qa" && has "$CALLED" "p4 cleanup tenant-b docs-qa" \
   && has "$CALLED" "p6 cleanup tenant-b smoke-1" && has "$OUT" "requests: rag=2 batch=1" && [[ -f "$REQFILE" ]]; then ok "RAG x2 and batch x1 cleaned"
else bad "happy path: rc=$RC $OUT"; fi

# 6: no request at all is fine and calls no cleanup.
run none 3600 3 3
[[ $RC == 0 ]] && has "$OUT" "rag=0 batch=0" && ! has "$CALLED" "cleanup" && ok "no request: nothing cleaned" || bad "no request: $OUT"

# 7-9: a failed read or an unsafe name stops before zdr-requests is deleted.
RAG_LIST='tenant-a docs-qa\n' run batch_readfail 3600 3 3
[[ $RC == 2 ]] && has "$OUT" "BatchTrainingJob list: READ_FAILED" && ! has "$CALLED" "delete app zdr-requests" && ! has "$CALLED" "cleanup" && ok "batch list read failure stops before delete" || bad "batch read fail: $OUT"
run rag_readfail 3600 3 3
[[ $RC == 2 ]] && has "$OUT" "RAGSandbox list: READ_FAILED" && ! has "$CALLED" "delete app zdr-requests" && ok "RAG list read failure stops before delete" || bad "rag read fail: $OUT"
RAG_LIST='tenant-a Bad_Name\n' run unsafe 3600 3 3
[[ $RC == 2 ]] && has "$OUT" "unsafe RAG request name" && ! has "$CALLED" "delete app zdr-requests" && ok "unsafe name stops before delete" || bad "unsafe name: $OUT"
BATCH_LIST='tenant-a x;rm\n' run unsafe_batch 3600 3 3
[[ $RC == 2 ]] && has "$OUT" "unsafe batch request name" && ! has "$CALLED" "delete app zdr-requests" && ok "unsafe batch name stops before delete" || bad "unsafe batch name: $OUT"
run app_readfail 3600 3 3
[[ $RC == 2 ]] && has "$OUT" "zdr-requests: READ_FAILED" && ! has "$CALLED" "delete app" && ok "app read failure stops" || bad "app read fail: $OUT"

# 10-11: a bucket read that is not a 404 is never "gone"; a bucket still there stops.
RAG_LIST='tenant-a docs-qa\n' run bucket403 3600 3 3
[[ $RC == 2 ]] && has "$OUT" "READ_FAILED (never taken as gone)" && ! has "$CALLED" "p4 cleanup" && ok "bucket 403 is not gone" || bad "bucket 403: $OUT"
RAG_LIST='tenant-a docs-qa\n' run bucket_left 3600 3 3
[[ $RC == 2 ]] && has "$OUT" "still present" && ! has "$CALLED" "p4 cleanup" && ok "bucket still present stops" || bad "bucket left: $OUT"

# 12-14: resume uses the saved list; no saved list after the delete stops; a bad saved line stops.
mkdir -p "$T/state-resume"; touch "$T/state-resume/deleted"
h="$T/home-resume"; rm -rf "$h"; mkdir -p "$h/zdr-p8-raw/P8-L3-20261208-01"
printf '# saved\nrag tenant-a docs-qa\nbatch tenant-a smoke-1\n' > "$h/zdr-p8-raw/P8-L3-20261208-01/requests.txt"
KEEP=1 run resume 3600 3 3
[[ $RC == 0 ]] && has "$OUT" "using the saved list" && has "$CALLED" "p4 cleanup tenant-a docs-qa" && has "$CALLED" "p6 cleanup tenant-a smoke-1" && ok "resume cleans the saved list" || bad "resume: rc=$RC $OUT"

mkdir -p "$T/state-gone"; touch "$T/state-gone/deleted"
run gone 3600 3 3
[[ $RC == 2 ]] && has "$OUT" "no saved list exists" && ! has "$CALLED" "cleanup" && ok "deleted app without a saved list stops" || bad "gone: $OUT"

RAG_LIST='tenant-c docs-qa\n' run badtenant 3600 3 3
[[ $RC == 2 ]] && has "$OUT" "bad line" && ! has "$CALLED" "delete app zdr-requests" && ok "unknown tenant stops" || bad "bad tenant: $OUT"

echo "down_offline: $pass passed, $fail failed"
(( fail == 0 ))
