#!/usr/bin/env bash
# Offline test of finish() in tests/isolation/run.sh (addendum A7, campaign-v1.2). No cluster, no AWS.
#
# Window P9-L3-20261210-01, suite 2: experiments/run_trial.sh exports MSYS_NO_PATHCONV=1 and hands the suite an
# absolute MSYS path for OUT (/r/... or /c/...). finish() wrote OUT with a shell redirect (fine), then read it back
# with `jq ... "$OUT"`. Native jq on Git for Windows cannot open an unconverted /r/... path: the summary read exited 2
# and `set -e` ended the suite with exit 2 after 82/82 cases had passed (the eks "skipped == 0" read has the same fault).
# The fix reads OUT through stdin (`jq ... < "$OUT"`): bash opens the file, jq never sees the path.
#
# This test takes finish() verbatim from run.sh, runs it with an absolute POSIX path and MSYS_NO_PATHCONV=1, and checks:
#   1. all cases PASS, 0 skipped        -> "total 2, pass 2, fail 0, skipped 0", RESULT: PASS, exit 0
#   2. a skipped case in eks mode       -> RESULT: FAIL (skipped cases in eks mode), exit 1 (the check still bites)
#   3. a failed case (bad=1)            -> RESULT: FAIL, exit 1
# On Linux or macOS the path form is harmless, so case 1 passes before and after the fix there; on Git for Windows
# case 1 fails on the old code with exit 2, as suite 2 did (mutation check: RUN_SH=<old run.sh> bash tests/isolation/finish_out_path_offline.sh).
#
# Usage: bash tests/isolation/finish_out_path_offline.sh     (RUN_SH=<path> to test another copy)
set -uo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
RUN_SH="${RUN_SH:-$REPO/tests/isolation/run.sh}"
command -v jq >/dev/null || { echo "SKIP  jq not installed"; exit 0; }
FN="$(sed -n '/^finish() {/,/^}/p' "$RUN_SH")"
[[ "$FN" == *'RESULT: PASS'* ]] || { echo "FAIL  finish() not found in $RUN_SH"; exit 1; }

T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
T="$(cd "$T" && pwd)"   # absolute POSIX form, as run_trial.sh passes it (/tmp/..., /c/..., /r/...)
pass=0; fail=0
ok()  { echo "PASS  $*"; pass=$((pass + 1)); }
bad() { echo "FAIL  $*"; fail=$((fail + 1)); }

# run_finish CASES_JSON BAD -> sets OUT_TEXT and RC. finish() runs in a subshell because it calls exit.
run_finish() {
  OUT_TEXT="$(
    set -e   # as in run.sh (set -euo pipefail)
    export MSYS_NO_PATHCONV=1
    MODE=eks RUN_ID=offline-suite SANDBOX=docs-qa IMG=img OUT="$T/acceptance.json" CLEANUP_STATE=verified-empty LBL=app.kubernetes.io/name=zdr-isolation
    cases="$1"; bad="$2"; CLEANED=0
    cleanup() { :; }
    record() { :; }
    eval "$FN"
    finish enforced
  )"; RC=$?
}

two_pass='[{"id":"a","result":"PASS"},{"id":"b","result":"PASS"}]'
run_finish "$two_pass" 0
[[ $RC == 0 && "$OUT_TEXT" == *"total 2, pass 2, fail 0, skipped 0"* && "$OUT_TEXT" == *"RESULT: PASS (enforced, $T/acceptance.json)"* ]] \
  && ok "absolute OUT under MSYS_NO_PATHCONV=1: summary read, RESULT: PASS" \
  || bad "absolute OUT under MSYS_NO_PATHCONV=1: rc=$RC $(tr '\n' ' ' <<< "$OUT_TEXT")"

run_finish '[{"id":"a","result":"PASS"},{"id":"b","result":"SKIPPED_NEEDS_EKS"}]' 0
[[ $RC == 1 && "$OUT_TEXT" == *"skipped 1"* && "$OUT_TEXT" == *"RESULT: FAIL (skipped cases in eks mode)"* ]] \
  && ok "eks with a skipped case still fails" || bad "skipped case: rc=$RC $(tr '\n' ' ' <<< "$OUT_TEXT")"

run_finish '[{"id":"a","result":"PASS"},{"id":"b","result":"FAIL"}]' 1
[[ $RC == 1 && "$OUT_TEXT" == *"fail 1"* && "$OUT_TEXT" == *"RESULT: FAIL (enforced,"* ]] \
  && ok "a failed case still fails" || bad "failed case: rc=$RC $(tr '\n' ' ' <<< "$OUT_TEXT")"

echo "RESULT: $([[ $fail == 0 ]] && echo PASS || echo FAIL) ($pass passed, $fail failed)"
[[ $fail == 0 ]]
