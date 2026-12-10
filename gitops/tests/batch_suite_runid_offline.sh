#!/usr/bin/env bash
# Offline test of the batch-suite.sh run-id guard (addendum A8, window P9-2, 10/12).
# In eks mode the suite must accept P6-P9 window run ids and refuse every other id before any kubectl call.
# The script is run with no phase, so an accepted id ends at the usage text (exit 2) and never reaches a cluster.
# SUITE=<path> tests another copy (mutation check against the pre-A8 file).
set -uo pipefail
cd "$(dirname "$0")/../.."
SUITE="${SUITE:-gitops/tests/batch-suite.sh}"
pass=0; fail=0
t() { # ID EXPECT(accept|refuse)
  local out got
  out="$(MODE=eks CTX=offline-no-cluster RUN_ID="$1" bash "$SUITE" 2>&1)"
  if grep -q 'FAIL  export RUN_ID=' <<<"$out"; then got=refuse; else got=accept; fi
  if [[ "$got" == "$2" ]]; then echo "PASS  $1 -> $got"; pass=$((pass+1)); else echo "FAIL  $1 -> $got (expected $2)"; fail=$((fail+1)); fi
}
t P6-L3-20261120-01 accept
t P8-L3-20261209-02 accept
t P9-L3-20261210-02 accept
t P5-L3-20261110-01 refuse
t P10-L3-20261220-01 refuse
t P9-L3-2026121-02 refuse
t P9-L2-20261210-02 refuse
t "" refuse
echo "RESULT: $([[ $fail == 0 ]] && echo PASS || echo FAIL) ($pass passed, $fail failed)"
[[ $fail == 0 ]]
