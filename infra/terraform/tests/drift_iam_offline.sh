#!/usr/bin/env bash
# Offline IAM matrix for the P8 drift-lab roles (DRF-93): evaluates every case
# of tests/drift_iam_matrix.json on tests/p8_approved_policies.json with the
# shared evaluator tests/iam_offline_eval.jq. No AWS. It is an approximation:
# scripts/drift_iam_check.sh runs the same matrix through AWS IAM simulation.
# Usage, from infra/terraform: bash tests/drift_iam_offline.sh
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
sed 's/ACCT/000000000000/g' tests/p8_approved_policies.json > "$tmp/policies.json"
sed 's/ACCT/000000000000/g' tests/drift_iam_matrix.json > "$tmp/matrix.json"
roles='{"provider":"p8-crossplane-ec2","injector":"p8-drift-injector"}'
jq -r --argjson roles "$roles" --slurpfile m "$tmp/matrix.json" -f tests/iam_offline_eval.jq "$tmp/policies.json" > "$tmp/out" \
    || { echo "RESULT: FAIL (evaluator error)"; exit 1; }
out="$(tr -d '\r' < "$tmp/out")"
grep -v '^ok' <<< "$out" || true
n="$(grep -c . <<< "$out")"; bad="$(grep -c '^WRONG' <<< "$out" || true)"
denies="$(jq '[.cases[] | select(.expect == "implicitDeny")] | length' tests/drift_iam_matrix.json | tr -d '\r')"
echo "cases=$n wrong=$bad denies=$denies"
(( bad == 0 && n >= 40 && denies >= 20 )) || { echo "RESULT: FAIL"; exit 1; }
echo "RESULT: PASS (offline approximation; drift_iam_check.sh simulates in AWS)"
