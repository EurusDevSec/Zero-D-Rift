#!/usr/bin/env bash
# LAB=recovery runs the recovery roles (DRF-95): recovery_iam_matrix.json on
# p8_recovery_policies.json.
# Offline IAM matrix for the P8 drift-lab roles (DRF-93): evaluates every case
# of tests/drift_iam_matrix.json on tests/p8_approved_policies.json with the
# shared evaluator tests/iam_offline_eval.jq. No AWS. It is an approximation:
# scripts/drift_iam_check.sh runs the same matrix through AWS IAM simulation.
# Usage, from infra/terraform: bash tests/drift_iam_offline.sh
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
pol=p8_approved_policies mat=drift_iam_matrix min="40 20"
roles='{"provider":"p8-crossplane-ec2","injector":"p8-drift-injector"}'
if [[ "${LAB:-drift}" == recovery ]]; then
    pol=p8_recovery_policies mat=recovery_iam_matrix min="37 20"
    roles='{"operator":"p8-recovery-operator","tools":"p8-recovery-tools","app":"p8-recovery-app"}'
fi
read -r min_cases min_denies <<< "$min"
sed 's/ACCT/000000000000/g' "tests/$pol.json" > "$tmp/policies.json"
sed 's/ACCT/000000000000/g' "tests/$mat.json" > "$tmp/matrix.json"
jq -r --argjson roles "$roles" --slurpfile m "$tmp/matrix.json" -f tests/iam_offline_eval.jq "$tmp/policies.json" > "$tmp/out" \
    || { echo "RESULT: FAIL (evaluator error)"; exit 1; }
out="$(tr -d '\r' < "$tmp/out")"
grep -v '^ok' <<< "$out" || true
n="$(grep -c . <<< "$out")"; bad="$(grep -c '^WRONG' <<< "$out" || true)"
denies="$(jq '[.cases[] | select(.expect == "implicitDeny")] | length' "tests/$mat.json" | tr -d '\r')"
echo "cases=$n wrong=$bad denies=$denies"
(( bad == 0 && n >= min_cases && denies >= min_denies )) || { echo "RESULT: FAIL"; exit 1; }
echo "RESULT: PASS (offline approximation; drift_iam_check.sh simulates in AWS)"
