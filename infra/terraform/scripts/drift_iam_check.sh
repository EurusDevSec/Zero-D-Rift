#!/usr/bin/env bash
# P8 drift-lab role check (DRF-93, SPEC-P8 P8-T2 A). Read-only: Access Analyzer
# validation and an IAM simulation of the allow/deny matrix in
# tests/drift_iam_matrix.json for the provider-aws-ec2 role and the injector.
# Creates nothing. The same matrix runs offline in tests/drift_iam_offline.sh
# on tests/p8_approved_policies.json. Same structure as batch_iam_check.sh (P6).
# Usage, from infra/terraform with AWS_PROFILE/AWS_REGION exported:
#   ./scripts/drift_iam_check.sh tfplan        # policies from a saved P8 plan (before apply)
#   ./scripts/drift_iam_check.sh --principal   # the live roles (inside the window, after apply)
# LAB=recovery checks the recovery-lab roles instead (DRF-95): operator, tools, app,
# with tests/recovery_iam_matrix.json.
# Each simulation names one resource. AWS also authorizes the group of a rule
# call; that combined check is shown only by the real calls in the spike.
# The account ID is read at runtime and never printed.
set -euo pipefail

: "${AWS_PROFILE:?export AWS_PROFILE first}"
export MSYS_NO_PATHCONV=1
src="${1:?usage: drift_iam_check.sh <saved P8 plan> | --principal}"
cd "$(dirname "$0")/.."
LAB="${LAB:-drift}"
[[ "$LAB" == drift || "$LAB" == recovery ]] || { echo "LAB must be drift or recovery"; exit 2; }
matrix="tests/${LAB}_iam_matrix.json"
# A missing or broken matrix must fail, not skip every simulation (Codex P6 R1).
cases="$(jq -e '.cases | if type == "array" and length > 0 then length else error("no cases") end' "$matrix" 2>/dev/null)" \
    || { echo "FAIL  matrix $matrix unreadable, invalid or empty"; echo "RESULT: FAIL"; exit 1; }
cases="${cases//[^0-9]/}"   # Windows jq ends lines with CR
# stderr of aws can hold ARNs or the account ID: it is discarded, errors are fixed codes.

failed=0
pass() { echo "PASS  $1"; }
fail() { echo "FAIL  $1"; failed=1; }

declare -A role_name=([provider]=zero-drift-p8-crossplane-ec2 [injector]=zero-drift-p8-drift-injector)
declare -A policy_name=([provider]=p8-crossplane-ec2 [injector]=p8-drift-injector)
declare -A subject=([provider]=system:serviceaccount:crossplane-system:provider-aws-ec2)
owner_role=injector
if [[ "$LAB" == recovery ]]; then
    role_name=([operator]=zero-drift-p8-recovery-operator [tools]=zero-drift-p8-recovery-tools [app]=zero-drift-p8-recovery-app)
    policy_name=([operator]=p8-recovery-operator [tools]=p8-recovery-tools [app]=p8-recovery-app)
    subject=([tools]=system:serviceaccount:zdr-recovery:recovery-tools [app]=system:serviceaccount:zdr-recovery:recovery-app)
    owner_role=operator
fi

acct="$(timeout 60 aws sts get-caller-identity --query Account --output text </dev/null 2>/dev/null)" \
    || { echo "FAIL  sts get-caller-identity: READ_FAILED"; echo "RESULT: FAIL"; exit 1; }
acct="${acct%$'\r'}"
declare -A policy=()  # role key -> policy JSON (plan mode)

if [[ "$src" != "--principal" ]]; then
    plan_json="$(terraform show -json "$src")"
    for key in "${!role_name[@]}"; do
        # -r: the plan holds the policy as a JSON string; -c would pass it quoted
        # and every simulation would fail InvalidInput (P6 window gate, 26/11).
        doc="$(jq -r --arg n "${policy_name[$key]}" '
            [.resource_changes[] | select(.type == "aws_iam_role_policy" and .change.after.name == $n) | .change.after.policy // empty]
            | first // empty' <<< "$plan_json")"
        [[ -z "$doc" ]] && { fail "no known policy for $key: was the plan made with enable_${LAB}_lab=true?"; continue; }
        policy[$key]="$doc"
        findings="$(timeout 60 aws accessanalyzer validate-policy --policy-type IDENTITY_POLICY --policy-document "$doc" \
            --query 'findings[].findingType' --output json </dev/null 2>/dev/null || echo '["READ_FAILED"]')"
        bad="$(jq '[.[] | select(. == "ERROR" or . == "SECURITY_WARNING")] | length' <<< "$findings")"
        [[ "$findings" != *READ_FAILED* && "$bad" == 0 ]] && pass "Access Analyzer $key: 0 ERROR/SECURITY_WARNING" || fail "Access Analyzer $key: $(jq -c . <<< "$findings")"
    done
    unset plan_json
else
    issuer="$(timeout 60 aws eks describe-cluster --name "${CLUSTER_NAME:-zero-drift}" --query 'cluster.identity.oidc.issuer' --output text </dev/null 2>/dev/null | tr -d '\r' | sed 's#^https://##')"
    for key in "${!subject[@]}"; do
        trust="$(timeout 60 aws iam get-role --role-name "${role_name[$key]}" --query 'Role.AssumeRolePolicyDocument' --output json </dev/null 2>/dev/null || echo '{}')"
        ok="$(jq -r --arg i "$issuer" --arg sub "${subject[$key]}" '
            .Statement as $s | $s[0].Condition as $c
            | [($s | length == 1), $s[0].Effect == "Allow", $s[0].Action == "sts:AssumeRoleWithWebIdentity",
               ($s[0].Principal.Federated | endswith(":oidc-provider/" + $i)),
               ($c.StringEquals[$i + ":aud"] == "sts.amazonaws.com"),
               ($c.StringEquals[$i + ":sub"] == $sub),
               (($c | keys) == ["StringEquals"])] | all' <<< "$trust" 2>/dev/null || echo false)"
        [[ "$ok" == true ]] && pass "live trust ${role_name[$key]}: this cluster's OIDC, StringEquals ${subject[$key]}"         || fail "live trust ${role_name[$key]} is not the approved shape"
    done
    trust="$(timeout 60 aws iam get-role --role-name "${role_name[$owner_role]}" --query 'Role.AssumeRolePolicyDocument' --output json </dev/null 2>/dev/null || echo '{}')"
    ok="$(jq -r --arg want "arn:aws:iam::$acct:role/${BOOTSTRAP_ROLE:-zero-drift-bootstrap}" '
        .Statement as $s
        | [($s | length == 1), $s[0].Effect == "Allow", $s[0].Action == "sts:AssumeRole",
           ($s[0].Principal.AWS == $want), ($s[0].Condition == null)] | all' <<< "$trust" 2>/dev/null || echo false)"
    [[ "$ok" == true ]] && pass "live trust ${role_name[$owner_role]}: only the bootstrap role may assume it"         || fail "live trust ${role_name[$owner_role]} is not the approved shape"
    if [[ "$LAB" == recovery ]]; then
        # The one policy a plan cannot show: it must name only the source's master secret.
        want="$(timeout 60 aws rds describe-db-instances --db-instance-identifier zero-drift-recovery-source --query 'DBInstances[0].MasterUserSecret.SecretArn' --output text </dev/null 2>/dev/null | tr -d '\015')"
        ok="$(timeout 60 aws iam get-role-policy --role-name zero-drift-p8-recovery-tools --policy-name p8-recovery-master --query PolicyDocument --output json </dev/null 2>/dev/null | jq -r --arg w "$want" '[(.Statement | length == 1), ([.Statement[0].Action] | flatten == ["secretsmanager:GetSecretValue"]), ([.Statement[0].Resource] | flatten == [$w]), ($w | startswith("arn:"))] | all' || echo false)"
        [[ "$ok" == true ]] && pass "live p8-recovery-master: only the source's master secret" || fail "live p8-recovery-master is not the approved shape"
        unset want
    fi
    unset issuer trust
fi

# One simulation call per matrix row, so every decision is printed.
ran=0
while IFS=$'\t' read -r key expect action resource ctx; do
    ctx="${ctx%$'\r'}"
    resource="${resource//ACCT/$acct}"; shown="${resource//$acct/<ACCOUNT>}"
    entries=()
    if [[ "$ctx" != "{}" ]]; then
        while IFS=$'\t' read -r k v; do
            entries+=("ContextKeyName=$k,ContextKeyValues=${v%$'\r'},ContextKeyType=string")
        done < <(jq -r 'to_entries[] | [.key, .value] | @tsv' <<< "$ctx")
    fi
    ctx_args=()
    (( ${#entries[@]} )) && ctx_args=(--context-entries "${entries[@]}")
    if [[ "$src" == "--principal" ]]; then
        got="$(timeout 60 aws iam simulate-principal-policy --policy-source-arn "arn:aws:iam::$acct:role/${role_name[$key]}" \
            --action-names "$action" --resource-arns "$resource" "${ctx_args[@]}" \
            --query 'EvaluationResults[0].EvalDecision' --output text </dev/null 2>/dev/null || echo READ_FAILED)"
    else
        [[ -n "${policy[$key]:-}" ]] || { fail "$key: no policy to simulate"; continue; }
        got="$(timeout 60 aws iam simulate-custom-policy --policy-input-list "${policy[$key]}" \
            --action-names "$action" --resource-arns "$resource" "${ctx_args[@]}" \
            --query 'EvaluationResults[0].EvalDecision' --output text </dev/null 2>/dev/null || echo READ_FAILED)"
    fi
    got="${got%$'\r'}"
    [[ "$got" == "$expect" ]] && pass "$key  $expect  $action  $shown $ctx" || fail "$key  $action  $shown $ctx: got $got, expected $expect"
    ran=$((ran + 1))
done < <(jq -r '.cases[] | [.role, .expect, .action, .resource, (.context // {} | tojson)] | @tsv' "$matrix")

unset acct
[[ "$ran" == "$cases" ]] || fail "simulated $ran of $cases matrix rows"
echo
if (( failed )); then echo "RESULT: FAIL"; exit 1; fi
echo "RESULT: PASS (simulation only; the real proof is the spike and the P8-T2 C negative)"
