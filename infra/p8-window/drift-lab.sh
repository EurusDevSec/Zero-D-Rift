#!/usr/bin/env bash
# P8 drift-lab window helper (DRF-93, SPEC-P8 P8-T2 A, D3; runbook
# docs/runbooks/P8_SG_DRIFT.md). The provider role ARN and the VPC ID are
# window-only values that hold the account ID or a resource ID: they are read
# into variables and go straight into kubectl; they are never printed or written.
# Run from anywhere, with the bootstrap session (MFA fresh) and the EKS kubeconfig:
#   AWS_PROFILE=zdr-tf AWS_REGION=us-east-1 RUN_ID=P8-L3-20261203-01 EXPIRES_AT=2026-12-03T12:00:00Z \
#     infra/p8-window/drift-lab.sh apps
#
#   drift-lab.sh apps       render drift-lab-apps.yaml.tmpl and apply both Applications
#   drift-lab.sh status     yes/no, conditions and the --poll value; no IDs
#   drift-lab.sh teardown   delete the lab app, wait until the group is gone on AWS,
#                           then delete the provider app (order matters, see the template)
#
# A failed read prints READ_FAILED and fails; it is never taken as "absent".
set -euo pipefail
export MSYS_NO_PATHCONV=1
jq() { command jq "$@" | tr -d '\015'; }

cd "$(dirname "$0")/../.."
TF=infra/terraform
TMPL=infra/p8-window/drift-lab-apps.yaml.tmpl
KCTL=(kubectl --context zdr-eks)
die() { echo "FAIL  $*"; exit 1; }
: "${AWS_PROFILE:?export AWS_PROFILE=zdr-tf first}"
: "${AWS_REGION:?export AWS_REGION=us-east-1 first}"

lab_groups() { # -> number of lab-tagged groups on AWS, or READ_FAILED
    local n
    n="$(timeout 60 aws ec2 describe-security-groups --filters Name=tag:zero-drift.io/lab,Values=drift-sg \
        --query 'length(SecurityGroups)' --output text </dev/null 2>/dev/null | tr -d '\015')" || { echo READ_FAILED; return; }
    echo "$n"
}

cmd_apps() {
    [[ "${RUN_ID:-}" =~ ^P[89]-L3-[0-9]{8}-[0-9]{2}$ ]] || die "export RUN_ID=P<8-9>-L3-YYYYMMDD-NN (window request)"
    [[ "${EXPIRES_AT:-}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] || die "export EXPIRES_AT=YYYY-MM-DDTHH:MM:SSZ"
    local role vpc
    role="$(timeout 60 aws iam get-role --role-name zero-drift-p8-crossplane-ec2 --query Role.Arn --output text \
        </dev/null 2>/dev/null | tr -d '\015')" || die "provider role: READ_FAILED (applied with enable_drift_lab=true?)"
    vpc="$(terraform -chdir="$TF" output -raw vpc_id 2>/dev/null | tr -d '\015')" || die "terraform output vpc_id: READ_FAILED"
    [[ "$role" =~ ^arn:aws:iam::[0-9]{12}:role/zero-drift-p8-crossplane-ec2$ ]] || die "provider role ARN has an unexpected shape"
    [[ "$vpc" =~ ^vpc-[0-9a-f]{8,17}$ ]] || die "vpc_id has an unexpected shape"
    # Substitute exactly the four variables; anything else left as ${...} fails.
    PROVIDER_ROLE_ARN="$role" LAB_VPC_ID="$vpc" python -I -c '
import os, re, sys
t = open(sys.argv[1], encoding="utf-8").read()
keys = ("PROVIDER_ROLE_ARN", "LAB_VPC_ID", "RUN_ID", "EXPIRES_AT")
for k in keys:
    t = t.replace("${" + k + "}", os.environ[k])
left = re.findall(r"\$\{[A-Z_]+\}", t)
if left:
    sys.exit("unsubstituted: " + " ".join(sorted(set(left))))
sys.stdout.write(t)' "$TMPL" | "${KCTL[@]}" apply -f - >/dev/null 2>&1 || die "render or kubectl apply failed (no detail: output can hold IDs)"
    unset role vpc
    echo "OK    Applications zdr-drift-lab-provider and zdr-drift-lab applied (RUN_ID=$RUN_ID, EXPIRES_AT=$EXPIRES_AT)"
}

cmd_status() {
    local j
    for app in zdr-drift-lab-provider zdr-drift-lab; do
        j="$("${KCTL[@]}" -n argocd get application "$app" -o json 2>/dev/null)" || { echo "app $app: absent or READ_FAILED"; continue; }
        jq -r --arg a "$app" '"app \($a): sync=\(.status.sync.status // "-") health=\(.status.health.status // "-")"' <<< "$j"
    done
    j="$("${KCTL[@]}" get provider provider-aws-ec2 -o json 2>/dev/null)" && \
        jq -r '"provider: " + ([.status.conditions[]? | "\(.type)=\(.status)"] | join(" "))' <<< "$j" || echo "provider: absent or READ_FAILED"
    j="$("${KCTL[@]}" get deploymentruntimeconfig provider-aws-ec2 -o json 2>/dev/null)" && \
        jq -r '"runtime config args: " + ([.spec.deploymentTemplate.spec.template.spec.containers[]?.args[]?] | join(" "))
               + "; role annotation set: " + (if .spec.serviceAccountTemplate.metadata.annotations["eks.amazonaws.com/role-arn"] then "yes" else "no" end)' <<< "$j" \
        || echo "runtime config: absent or READ_FAILED"
    # The running Pod must carry the same --poll (the DRC only applies to new Pods).
    j="$("${KCTL[@]}" -n crossplane-system get pods -l pkg.crossplane.io/provider=provider-aws-ec2 -o json 2>/dev/null)" && \
        jq -r '"provider pods: \(.items | length); poll in pod args: " + ([.items[].spec.containers[].args[]? | select(startswith("--poll"))] | unique | join(","))' <<< "$j" \
        || echo "provider pods: READ_FAILED"
    for k in securitygroup.ec2.aws.m.upbound.io/drift-lab securitygroupingressrule.ec2.aws.m.upbound.io/drift-lab-declared; do
        j="$("${KCTL[@]}" -n zdr-drift-lab get "$k" -o json 2>/dev/null)" || { echo "${k#*/}: absent or READ_FAILED"; continue; }
        jq -r --arg k "${k#*/}" '"\($k): " + ([.status.conditions[]? | "\(.type)=\(.status)"] | join(" "))' <<< "$j"
    done
    echo "lab-tagged groups on AWS: $(lab_groups)"
}

cmd_teardown() {
    "${KCTL[@]}" -n argocd delete application zdr-drift-lab --ignore-not-found --wait=false >/dev/null 2>&1 || die "delete zdr-drift-lab failed"
    local i n
    for i in $(seq 1 40); do
        n="$(lab_groups)"
        [[ "$n" == 0 ]] && { echo "OK    lab group gone on AWS after ~$(( (i - 1) * 15 ))s"; break; }
        [[ "$i" == 40 ]] && die "lab group still present after 10 min (count=$n); provider app kept so the finalizer can run. Check status, then delete by tag by hand"
        sleep 15
    done
    "${KCTL[@]}" -n argocd delete application zdr-drift-lab-provider --ignore-not-found --wait=true --timeout=5m >/dev/null 2>&1 \
        || die "delete zdr-drift-lab-provider failed or timed out"
    echo "OK    provider app deleted; run inventory.sh and expect p8_lab_security_groups=0"
}

case "${1:-}" in
    apps) cmd_apps ;;
    status) cmd_status ;;
    teardown) cmd_teardown ;;
    *) echo "usage: drift-lab.sh apps|status|teardown"; exit 2 ;;
esac
