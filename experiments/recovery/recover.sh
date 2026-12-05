#!/usr/bin/env bash
# P8 data-recovery workflow (SPEC-P8 P8-T3, D5-D10, ADR-0011, DRF-95). One trial:
#   reset source -> snapshot -> [owner approves] -> data loss -> restore to a new
#   instance -> check its configuration -> nonce -> [owner approves] -> switch the
#   host in the application secret -> app reports the nonce -> checksum -> RTO, RPO
# "Operator-approved runbook automation" (D7): a person types both approvals.
#
# Usage, in the owner's terminal (it asks two questions), MFA fresh, recovery-lab.sh apps done:
#   AWS_PROFILE=zdr-tf AWS_REGION=us-east-1 RUN_ID=P8-L3-... EXPIRES_AT=... \
#     experiments/recovery/recover.sh trial zdr-h6-20261204T010203Z-001
#   recover.sh cleanup  <TRIAL>   secret back to the source; delete the trial's instance and snapshot
#   recover.sh negative <TRIAL>   IAM and the workflow refuse the shared database
#   WRONG_SG=1 recover.sh trial ...  the deliberately failed path (P8-T3.2): restore with the
#                                 default security group; must stop at the configuration check
# Safety: AWS calls run as zero-drift-p8-recovery-operator (trial names only; it cannot
# delete the source). The SQL target comes only from the describe result checked here,
# and recovery.py checks login and identity row again on the same connection. No ID,
# host or ARN is printed or written. Every run is official=false.
set -euo pipefail
export MSYS_NO_PATHCONV=1
jq() { command jq "$@" | tr -d '\015'; }
cd "$(dirname "$0")/../.."
SRC=zero-drift-recovery-source SHARED=zero-drift-rag NS=zdr-recovery RELOAD=5
GAP_S="${GAP_S:-30}"          # writer keeps running this long after the snapshot is available
RESTORE_MAX_S=3600            # SPEC-P8 stop condition: not available after 60 minutes
die() { echo "recover: $*" >&2; exit 2; }
cmd="${1:-}" trial="${2:-}"
[[ "$cmd" =~ ^(trial|cleanup|negative)$ ]] || die "usage: recover.sh trial|cleanup|negative <TRIAL>"
[[ "$trial" =~ ^zdr-h6-[0-9]{8}T[0-9]{6}Z-[0-9]{3}$ ]] || die "trial must look like zdr-h6-<UTC>-<seq>"
: "${AWS_PROFILE:?export AWS_PROFILE=zdr-tf first}"
: "${AWS_REGION:?export AWS_REGION=us-east-1 first}"
name="zero-drift-recovery-${trial,,}"
out="${OUT:-$HOME/zdr-p8-raw}/$trial"; mkdir -p "$out"
ev="$out/events.jsonl"
rs() { python -I experiments/lib/recovery_state.py "$@" | tr -d '\015'; }
now() { date -u +%Y-%m-%dT%H:%M:%S.%3NZ; }
event() { # event <name> [json object to merge]
    jq -cn --arg e "$1" --arg u "$(now)" --argjson m "${2:-{\}}" '{event: $e, utc: $u} + $m' | tee -a "$ev"; }

# Operator session, one hour at most; its credentials are given only to aws calls.
acct="$(timeout 60 aws sts get-caller-identity --query Account --output text </dev/null 2>/dev/null | tr -d '\015')" || die "cannot read the caller identity (MFA expired?)"
creds="$(timeout 60 aws sts assume-role --role-arn "arn:aws:iam::$acct:role/zero-drift-p8-recovery-operator" \
    --role-session-name "$trial" --duration-seconds 3600 --query Credentials --output json </dev/null 2>/dev/null)" \
    || die "cannot assume the operator role (is enable_recovery_lab applied?)"
k1="$(jq -r .AccessKeyId <<< "$creds")" k2="$(jq -r .SecretAccessKey <<< "$creds")" k3="$(jq -r .SessionToken <<< "$creds")"
unset creds acct
op() { env -u AWS_PROFILE AWS_ACCESS_KEY_ID="$k1" AWS_SECRET_ACCESS_KEY="$k2" AWS_SESSION_TOKEN="$k3" timeout 90 aws "$@" </dev/null; }
opq() { op "$@" 2>/dev/null | tr -d '\015'; }
code() { grep -o -E '\(([A-Za-z.]+)\)' <<< "$1" | head -1 | tr -d '()'; }   # AWS error code only
describe() { opq rds describe-db-instances --db-instance-identifier "$1" --query 'DBInstances[0]' --output json; }
tool() { kubectl --context zdr-eks -n $NS exec deploy/recovery-tools -- python -m ragsandbox recovery "$@" </dev/null | tr -d '\015'; }
# The app's own answer on its current connection, with the Pod's clock.
app() { kubectl --context zdr-eks -n $NS exec deploy/recovery-app -- python -c '
import datetime, json, urllib.error, urllib.request
try: b = urllib.request.urlopen("http://localhost:8080/readyz", timeout=8).read()
except urllib.error.HTTPError as e: b = e.read()
d = json.loads(b); t = datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")
print(json.dumps({"utc": t, "ready": d.get("ready"), "marker": d.get("marker")}))' </dev/null 2>/dev/null | tr -d '\015' || echo '{}'; }
wait_for() { # wait_for <what> <seconds> <command...>; the command must print "yes"
    local what="$1" max="$2" end; shift 2; end=$(( SECONDS + max ))
    while (( SECONDS < end )); do [[ "$("$@" || true)" == yes ]] && return 0; sleep 3; done
    event failed "$(jq -cn --arg w "$what" '{waiting_for: $w}')" >/dev/null; die "timeout: $what (run: recover.sh cleanup $trial)"; }
ask() { # ask <step> <question>
    event "asked_$1" >/dev/null
    local answer; printf '\n%s\nType exactly "%s %s" to approve, anything else stops: ' "$2" "$1" "$trial"
    read -r answer; answer="${answer%$'\015'}"
    [[ "$answer" == "$1 $trial" ]] || { event stopped >/dev/null; die "not approved, stopped before the $1 step"; }
    event "approved_$1" >/dev/null; }
source_host() { # the only place a SQL target comes from
    local d bad; d="$(describe $SRC)" || die "source instance: READ_FAILED"
    bad="$(rs source <<< "$d")" || die "source instance refused, $bad"
    jq -r .Endpoint.Address <<< "$d"; }

cleanup() {
    local h; h="$(source_host)"
    tool switch --host "$h" >/dev/null || die "cannot switch the secret back to the source"
    if describe "$name" >/dev/null && [[ "$(describe "$name" | jq -r '.DBInstanceStatus // ""')" != deleting ]]; then
        op rds delete-db-instance --db-instance-identifier "$name" --skip-final-snapshot --delete-automated-backups >/dev/null 2>&1 || die "delete of the trial instance failed"
    fi
    if opq rds describe-db-snapshots --db-snapshot-identifier "$name" >/dev/null; then
        op rds delete-db-snapshot --db-snapshot-identifier "$name" >/dev/null 2>&1 || die "delete of the trial snapshot failed"
    fi
    gone() { local n; n="$(opq rds describe-db-instances --query "length(DBInstances[?starts_with(DBInstanceIdentifier,'zero-drift-recovery-zdr-')])" --output text)" || return 0
        local s; s="$(opq rds describe-db-snapshots --snapshot-type manual --query "length(DBSnapshots[?starts_with(DBSnapshotIdentifier,'zero-drift-recovery-')])" --output text)" || return 0
        [[ "$n$s" == 00 ]] && echo yes; }
    wait_for "trial leftovers deleted" 1200 gone
    event cleaned; }

negative() {
    local err
    for call in "delete-db-instance --db-instance-identifier $SHARED --skip-final-snapshot" \
                "create-db-snapshot --db-instance-identifier $SHARED --db-snapshot-identifier $name"; do
        # shellcheck disable=SC2086
        if err="$(op rds $call 2>&1 >/dev/null)"; then die "NOT DENIED: ${call%% *} on the shared database"; fi
        [[ "$(code "$err")" == AccessDenied ]] && echo "ok    IAM denies ${call%% *} on the shared database" || die "${call%% *}: $(code "$err"), expected AccessDenied"
    done
    if err="$(tool incident --host "$(source_host)" --instance $SHARED --trial "$trial" 2>&1)"; then die "NOT REFUSED: incident on the shared name"; fi
    [[ "$err" == *REFUSED* ]] && echo "ok    the workflow refuses the shared database name" || die "incident failed for another reason"; }

trial() {
    local host src new snap_id="$name" r nonce sg subnet pg v
    [[ -e "$ev" ]] && die "this trial ID already ran (see its events file)"
    # SRC_READY: nothing of an earlier trial may exist (D5).
    v="$(opq rds describe-db-snapshots --snapshot-type manual --query 'length(DBSnapshots)' --output text)" || die "snapshots: READ_FAILED"
    r="$(opq rds describe-db-instances --query "length(DBInstances[?starts_with(DBInstanceIdentifier,'zero-drift-recovery-zdr-')])" --output text)" || die "instances: READ_FAILED"
    [[ "$v$r" == 00 ]] || die "leftovers of an earlier trial exist (snapshots=$v instances=$r); run cleanup first"
    host="$(source_host)"
    tool switch --host "$host" >/dev/null && tool reset --host "$host" --instance $SRC --trial "$trial" >/dev/null || die "reset of the source failed"
    event reset
    ready_on_source() { [[ "$(app | jq -r 'select(.ready == true and .marker == null) | "yes"')" == yes ]] && echo yes; }
    wait_for "app healthy on the source" 120 ready_on_source
    sleep 35
    op rds create-db-snapshot --db-instance-identifier $SRC --db-snapshot-identifier "$snap_id" \
        --tags Key=Project,Value=Zero-D-Rift Key=Owner,Value=HoangLV Key=Environment,Value=PoC Key=ManagedBy,Value=RecoveryLab "Key=RunId,Value=$RUN_ID" "Key=ExpiresAt,Value=$EXPIRES_AT" Key=zero-drift.io/lab,Value=recovery >/dev/null 2>&1 || die "create-db-snapshot failed"
    event snapshot_started
    snap_ok() { [[ "$(opq rds describe-db-snapshots --db-snapshot-identifier "$snap_id" --query 'DBSnapshots[0].Status' --output text)" == available ]] && echo yes; }
    wait_for "snapshot available" 1800 snap_ok
    event snapshot_available
    sleep "$GAP_S"

    ask incident "Step 1 of 2: DROP the sentinel and application tables on $SRC (a lab database, snapshot available)."
    host="$(source_host)"   # checked again right before the data loss
    r="$(tool incident --host "$host" --instance $SRC --trial "$trial")" || die "incident refused or failed; nothing else was done"
    event incident "$(jq -c --argjson s $RELOAD '{utc: .t0, ledger_rows, secret_reload_seconds: $s}' <<< "$r")"

    src="$(describe $SRC)" || die "source: READ_FAILED"
    sg="$(jq -r '.VpcSecurityGroups[0].VpcSecurityGroupId' <<< "$src")"; subnet="$(jq -r .DBSubnetGroup.DBSubnetGroupName <<< "$src")"; pg="$(jq -r '.DBParameterGroups[0].DBParameterGroupName' <<< "$src")"
    sg_args=(--vpc-security-group-ids "$sg"); [[ "${WRONG_SG:-0}" == 1 ]] && sg_args=()   # no group given: RDS uses the VPC default
    r="$(op rds restore-db-instance-from-db-snapshot --db-instance-identifier "$name" --db-snapshot-identifier "$snap_id" \
        --db-instance-class db.t4g.micro --storage-type gp3 --db-subnet-group-name "$subnet" "${sg_args[@]}" --db-parameter-group-name "$pg" \
        --no-publicly-accessible --no-multi-az --no-auto-minor-version-upgrade --no-deletion-protection --backup-retention-period 0 \
        --tags Key=Project,Value=Zero-D-Rift Key=Owner,Value=HoangLV Key=Environment,Value=PoC Key=ManagedBy,Value=RecoveryLab "Key=RunId,Value=$RUN_ID" "Key=ExpiresAt,Value=$EXPIRES_AT" Key=zero-drift.io/lab,Value=recovery 2>&1 >/dev/null)" \
        || die "restore call failed: $(code "$r") (run: recover.sh cleanup $trial)"
    event restore_started
    restored_ok() { [[ "$(describe "$name" | jq -r .DBInstanceStatus)" == available ]] && echo yes; }
    wait_for "restored instance available" $RESTORE_MAX_S restored_ok
    event restore_available
    new="$(describe "$name")" || die "restored instance: READ_FAILED"
    v="$(jq -s . <<< "$src$new" | rs restored --identifier "$name")" || { event config_check "$(jq -cn --arg v "$v" '{result: $v}')"; die "configuration check failed, $v. The secret was not changed (run: recover.sh cleanup $trial)"; }
    event config_check '{"result": "OK"}'
    nonce="$(head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n')"
    new="$(jq -r .Endpoint.Address <<< "$new")"
    tool marker --host "$new" --instance $SRC --nonce "$nonce" >/dev/null || die "cannot write the nonce on the restored instance"

    ask switch "Step 2 of 2: point the application at the restored instance (configuration checked)."
    r="$(tool switch --host "$new")" || die "switch failed"
    event switched "$(jq -c '{utc}' <<< "$r")"
    see_nonce() { r="$(app)"; jq -r --arg n "$nonce" 'select(.ready == true and .marker == $n) | .utc' <<< "$r" > "$out/seen"; [[ -s "$out/seen" ]] && echo yes; }
    wait_for "app reports the nonce" 600 see_nonce
    v="$(tr -d '\015\012' < "$out/seen")"; rm -f "$out/seen"
    event nonce_reported "{\"utc\": \"$v\"}"; event app_healthy "{\"utc\": \"$v\"}"
    r="$(tool verify --host "$new" --trial "$trial")" || die "verifier failed"
    event verified "$(jq -c '{utc, checksum, rows, ledger_rows, last_restored_ts}' <<< "$r")"
    unset host new src sg nonce
    echo; rs result < "$ev" | tee "$out/result.json"
    echo "next: recover.sh cleanup $trial"; }

[[ "$cmd" != trial || ( -n "${RUN_ID:-}" && -n "${EXPIRES_AT:-}" ) ]] || die "export RUN_ID and EXPIRES_AT (window request)"
"$cmd"
