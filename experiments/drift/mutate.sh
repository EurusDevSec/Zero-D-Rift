#!/usr/bin/env bash
# P8 drift injector (SPEC-P8 P8-T2 B, D4, ADR-0010, DRF-93). Applies ONE
# registered mutation to the lab Security Group as the injector role and logs
# the request and response time in UTC. Read SPEC-P8 P8-T1 C for M1-M3.
#   M1   add a foreign inbound rule (tcp 8443 from 192.168.251.0/24)
#   M2   revoke the declared rule
#   M3   change the declared rule in place (source 192.168.252.0/24)
#   undo revoke every inbound rule that is not the declared rule (M1/M3 leftovers)
#   negative  P8-T2 C negative: the injector tries M1 on the EKS cluster security
#        group with --dry-run (nothing changes even if IAM were wrong); PASS only
#        on UnauthorizedOperation, DryRunOperation means the role is too broad
# Usage, with the owner's session (MFA fresh):
#   AWS_PROFILE=zdr-tf AWS_REGION=us-east-1 experiments/drift/mutate.sh M1 --run-id P8-L3-20261203-01-m1 --out <dir>
# Safety:
#   - no argument names a group: the group is found by the lab tag and must be
#     the only one, named zero-drift-p8-*; anything else is refused before a call;
#   - the call runs with the injector role's short session (IAM allows only
#     lab-tagged groups, tests/p8_approved_policies.json);
#   - nothing printed or written holds an AWS ID: errors keep only the AWS error
#     code, outputs only alias, UTC time, action and outcome (SPEC-P8 P8-T1 C).
set -euo pipefail
export MSYS_NO_PATHCONV=1

die() { echo "mutate: $*" >&2; exit 2; }
m="${1:-}"; shift || true
[[ "$m" =~ ^(M1|M2|M3|undo|negative)$ ]] || die "usage: mutate.sh M1|M2|M3|undo|negative --run-id ID --out DIR"
run_id=""; out=""
while (( $# )); do
    case "$1" in
        --run-id) run_id="${2:?}"; shift 2 ;;
        --out) out="${2:?}"; shift 2 ;;
        *) die "unknown argument $1" ;;
    esac
done
[[ "$run_id" =~ ^[A-Za-z0-9][A-Za-z0-9-]{2,60}$ ]] || die "--run-id: letters, digits and hyphens"
[[ -n "$out" ]] || die "--out DIR is required"
: "${AWS_PROFILE:?export AWS_PROFILE=zdr-tf first}"
: "${AWS_REGION:?export AWS_REGION=us-east-1 first}"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Windows python and jq write CRLF; a CR would stick to rule IDs and credentials
# (P5 DRF-71). pipefail keeps their exit status.
# Windows python needs Windows paths (MSYS_NO_PATHCONV is on for the aws args).
wp() { cygpath -m "$1" 2>/dev/null || printf '%s\n' "$1"; }
ds() { python -I "$(wp "$here/../lib/drift_state.py")" "$@" | tr -d '\015'; }
jq() { command jq "$@" | tr -d '\015'; }
now() { date -u +%Y-%m-%dT%H:%M:%S.%3NZ; }
mkdir -p "$out"
read -r m1_port m1_cidr m3_cidr d_port < <(ds params | tr -d '\r')

# 1. Assume the injector from the owner's session (D4). Credentials stay in this
#    process's environment only.
acct="$(timeout 60 aws sts get-caller-identity --query Account --output text </dev/null 2>/dev/null | tr -d '\r')" \
    || die "cannot read the caller identity (MFA expired?)"
if [[ "$m" == negative ]]; then # read with the owner's session; the injector cannot describe EKS
    node_sg="$(timeout 60 aws eks describe-cluster --name zero-drift --query cluster.resourcesVpcConfig.clusterSecurityGroupId --output text </dev/null 2>/dev/null | tr -d '\015')" || die "cannot read the cluster security group"
    [[ "$node_sg" =~ ^sg-[0-9a-f]+$ ]] || die "cluster security group has an unexpected shape"
fi
creds="$(timeout 60 aws sts assume-role --role-arn "arn:aws:iam::$acct:role/zero-drift-p8-drift-injector" \
    --role-session-name "zdr-inject-$run_id" --duration-seconds 900 --query Credentials --output json </dev/null 2>/dev/null)" \
    || die "cannot assume the injector role (is enable_drift_lab applied?)"
AWS_ACCESS_KEY_ID="$(jq -r .AccessKeyId <<< "$creds")"
AWS_SECRET_ACCESS_KEY="$(jq -r .SecretAccessKey <<< "$creds")"
AWS_SESSION_TOKEN="$(jq -r .SessionToken <<< "$creds")"
export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
unset AWS_PROFILE creds acct

# 2. The lab group: by tag, exactly one, named zero-drift-p8-* (not for negative).
[[ "$m" == negative ]] || {
groups="$(timeout 60 aws ec2 describe-security-groups --filters Name=tag:zero-drift.io/lab,Values=drift-sg \
    --query 'SecurityGroups[].[GroupId,GroupName]' --output text </dev/null 2>/dev/null | tr -d '\r')" \
    || die "describe-security-groups failed"
[[ "$(grep -c . <<< "$groups")" == 1 ]] || die "refused: expected exactly one lab-tagged group, found $(grep -c . <<< "$groups")"
read -r sg name <<< "$groups"
[[ "$name" == zero-drift-p8-* ]] || die "refused: the lab-tagged group is not named zero-drift-p8-*"
}
rules() { timeout 60 aws ec2 describe-security-group-rules --filters "Name=group-id,Values=$sg" --output json </dev/null 2>/dev/null; }

# 3. One call, timed. Only the AWS error code is kept (messages can hold IDs).
call() {
    local err rc=0
    request_utc="$(now)"
    err="$( { timeout 60 "$@" </dev/null >/dev/null; } 2>&1 )" || rc=$?
    response_utc="$(now)"
    if (( rc == 0 )); then outcome=ok; code=""
    else outcome=error; code="$(grep -o -E '\(([A-Za-z.]+)\)' <<< "$err" | head -1 | tr -d '()')"; code="${code:-exit-$rc}"; fi
}
case "$m" in
    M1) call aws ec2 authorize-security-group-ingress --group-id "$sg" \
            --ip-permissions "IpProtocol=tcp,FromPort=$m1_port,ToPort=$m1_port,IpRanges=[{CidrIp=$m1_cidr,Description=zdr-m1}]" ;;
    M2) rid="$(rules | ds target --mutation M2)" || die "refused: no single declared rule to revoke"
        call aws ec2 revoke-security-group-ingress --group-id "$sg" --security-group-rule-ids "$rid" ;;
    M3) rid="$(rules | ds target --mutation M3)" || die "refused: no single declared rule to change"
        call aws ec2 modify-security-group-rules --group-id "$sg" --security-group-rules \
            "SecurityGroupRuleId=$rid,SecurityGroupRule={IpProtocol=tcp,FromPort=$d_port,ToPort=$d_port,CidrIpv4=$m3_cidr,Description=zdr-m3}" ;;
    negative) call aws ec2 authorize-security-group-ingress --dry-run --group-id "$node_sg" --ip-permissions "IpProtocol=tcp,FromPort=$m1_port,ToPort=$m1_port,IpRanges=[{CidrIp=$m1_cidr,Description=zdr-negative}]"
        unset node_sg
        if [[ "$code" == UnauthorizedOperation ]]; then outcome=denied; else outcome=error; code="NOT_DENIED:${code:-ok}"; fi ;;
    undo) ids="$(rules | ds foreign | tr -d '\r')"
        if [[ -z "$ids" ]]; then request_utc="$(now)"; response_utc="$request_utc"; outcome="nothing-to-undo"; code=""
        else
            # shellcheck disable=SC2086  # one argument per rule ID
            call aws ec2 revoke-security-group-ingress --group-id "$sg" --security-group-rule-ids $ids
        fi ;;
esac
unset sg rid ids

jq -n --arg run "$run_id" --arg m "$m" --arg rq "$request_utc" --arg rs "$response_utc" --arg o "$outcome" --arg c "$code" \
    '{run_id: $run, mutation: $m, actor: "injector", group: (if $m == "negative" then "eks-cluster" else "lab" end), request_utc: $rq, response_utc: $rs, outcome: $o, error_code: (if $c == "" then null else $c end)}' \
    | tee "$out/mutation-$m.json"
[[ "$outcome" != error ]]
