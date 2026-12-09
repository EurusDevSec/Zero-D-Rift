#!/usr/bin/env bash
# Offline test of experiments/drift/mutate.sh and observe.sh (DRF-93). Stub `aws`
# and `kubectl` on PATH keep a fake lab group in a temp file; a fake "provider"
# restores the declared state 8 s after a change. No AWS or cluster call.
#   bash tests/experiments/drift_scripts_offline.sh
set -uo pipefail
export MSYS_NO_PATHCONV=1
cd "$(dirname "$0")/../.."
root="$(pwd)"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
# PATH needs the POSIX form (a "C:" would split PATH and reach the real aws CLI);
# files read by the native Windows jq need the mixed form C:/... .
bin="$tmp/bin"; mkdir -p "$bin"
work="$(cygpath -m "$tmp" 2>/dev/null || echo "$tmp")"
export STUB_STATE="$work/state.json" STUB_GROUPS="$work/groups.txt" STUB_CREDLOG="$work/credlog.txt"
fail=0
ok() { echo "ok    $*"; }
bad() { echo "FAIL  $*"; fail=1; }

cat > "$bin/aws" <<'STUB'
#!/usr/bin/env bash
# Fake AWS CLI for the drift scripts. State: $STUB_STATE (rules), $STUB_GROUPS (group lines).
args="$*"
declared='{"SecurityGroupRuleId":"sgr-0aaaaaaaaaaaaaaa1","IsEgress":false,"IpProtocol":"tcp","FromPort":5432,"ToPort":5432,"CidrIpv4":"192.168.250.0/24","Tags":[{"Key":"zero-drift.io/lab","Value":"drift-sg"}]}'
egress='{"SecurityGroupRuleId":"sgr-0eeeeeeeeeeeeeee1","IsEgress":true,"IpProtocol":"-1","FromPort":-1,"ToPort":-1,"CidrIpv4":"0.0.0.0/0","Tags":[]}'
[[ -f "$STUB_STATE" ]] || echo "{\"SecurityGroupRules\":[$declared,$egress]}" > "$STUB_STATE"
heal() { # the fake provider: ${STUB_HEAL_AFTER:-8} s after the last change, restore the declared state with a new rule ID
    local age=$(( $(date +%s) - $(date -r "$STUB_STATE" +%s) ))
    if (( age >= ${STUB_HEAL_AFTER:-8} )) && ! jq -e '[.SecurityGroupRules[] | select(.IsEgress|not)] | length == 1 and .[0].CidrIpv4 == "192.168.250.0/24"' "$STUB_STATE" >/dev/null; then
        echo "{\"SecurityGroupRules\":[${declared/aaaaaaaaaaaaaaa1/bbbbbbbbbbbbbbb2},$egress]}" > "$STUB_STATE"
    fi
}
case "$args" in
    "sts get-caller-identity"*) echo 000000000000 ;;
    "sts assume-role"*) echo '{"AccessKeyId":"AKIATEST","SecretAccessKey":"x","SessionToken":"y"}' ;;
    "ec2 describe-security-groups"*length*) grep -c . "$STUB_GROUPS" || true ;;
    "ec2 describe-security-groups"*) cat "$STUB_GROUPS" ;;
    # STUB_READ_DELAY: the reply reflects the state when the call starts but returns late, like a slow AWS read.
    # F5 (pilot 09/12): the observer resolves the session once. Fake values only, shaped unlike real keys.
    "configure export-credentials"*) [[ "${STUB_NO_EXPORT:-0}" == 1 ]] && exit 255
        printf 'AWS_ACCESS_KEY_ID=ASIAOFFLINEFAKE01\nAWS_SECRET_ACCESS_KEY=offline-fake-secret-value\nAWS_SESSION_TOKEN=offline-fake-token\n' ;;
    # STUB_CREDLOG: which credentials each read used (profile name or key id), to prove the observer's choice.
    "ec2 describe-security-group-rules"*) echo "${AWS_PROFILE:-none} ${AWS_ACCESS_KEY_ID:-none}" >> "$STUB_CREDLOG"
        heal; r="$(cat "$STUB_STATE")"; sleep "${STUB_READ_DELAY:-0}"; echo "$r" ;;
    "eks describe-cluster"*) echo sg-0c0ffee0c0ffee000 ;;
    "ec2 authorize-security-group-ingress"*)
        if [[ "$args" == *"--dry-run"* ]]; then # the negative test: IAM decides, nothing changes
            [[ "${STUB_NODE_ALLOW:-0}" == 1 ]] && echo "An error occurred (DryRunOperation) when calling" >&2 \
                || echo "An error occurred (UnauthorizedOperation) when calling" >&2
            exit 254
        fi
        [[ "$args" == *"--group-id sg-0lab"* ]] || { echo "An error occurred (UnauthorizedOperation) when calling" >&2; exit 254; }
        jq '.SecurityGroupRules += [{"SecurityGroupRuleId":"sgr-0fffffffffffffff1","IsEgress":false,"IpProtocol":"tcp","FromPort":8443,"ToPort":8443,"CidrIpv4":"192.168.251.0/24","Tags":[]}]' \
            "$STUB_STATE" > "$STUB_STATE.n" && mv "$STUB_STATE.n" "$STUB_STATE" ;;
    "ec2 revoke-security-group-ingress"*)
        for id in ${args#*--security-group-rule-ids }; do
            jq --arg id "$id" '.SecurityGroupRules |= map(select(.SecurityGroupRuleId != $id))' "$STUB_STATE" > "$STUB_STATE.n" && mv "$STUB_STATE.n" "$STUB_STATE"
        done ;;
    "ec2 modify-security-group-rules"*)
        jq '.SecurityGroupRules |= map(if .IsEgress|not then .CidrIpv4 = "192.168.252.0/24" else . end)' "$STUB_STATE" > "$STUB_STATE.n" && mv "$STUB_STATE.n" "$STUB_STATE" ;;
    *) echo "stub aws: unexpected: $args" >&2; exit 99 ;;
esac
STUB
cat > "$bin/kubectl" <<'STUB'
#!/usr/bin/env bash
[[ "$1 $2" == "--context zdr-eks" ]] || { echo "stub kubectl: context must be explicit" >&2; exit 99; }
case "$*" in
    *"get events"*) now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
        echo "{\"items\":[{\"involvedObject\":{\"kind\":\"SecurityGroupIngressRule\",\"name\":\"drift-lab-declared\"},\"lastTimestamp\":\"$now\",\"type\":\"Normal\",\"reason\":\"CreatedExternalResource\",\"message\":\"sgr-0bbbbbbbbbbbbbbb2\"}]}" ;;
    *" logs "*) echo "{\"level\":\"debug\",\"ts\":\"$(date -u +%Y-%m-%dT%H:%M:%S.000Z)\",\"msg\":\"External resource differs from desired state\",\"name\":\"drift-lab-declared\",\"id\":\"sg-0lab\"}" ;;
    *) echo "stub kubectl: unexpected: $*" >&2; exit 99 ;;
esac
STUB
chmod +x "$bin/aws" "$bin/kubectl"
# Even if a stub were missed, the real CLI must not authenticate: a profile that
# does not exist and empty config and credential files.
: > "$tmp/empty"
export PATH="$bin:$PATH" AWS_PROFILE=zdr-offline-stub AWS_REGION=us-east-1 \
    AWS_CONFIG_FILE="$work/empty" AWS_SHARED_CREDENTIALS_FILE="$work/empty"
[[ "$(command -v aws)" == "$bin/aws" && "$(command -v kubectl)" == "$bin/kubectl" ]] \
    || { echo "FAIL  stubs are not first on PATH: refusing to run"; exit 1; }

M="$root/experiments/drift/mutate.sh"; O="$root/experiments/drift/observe.sh"
echo -e "sg-0lab\tzero-drift-p8-drift-lab" > "$STUB_GROUPS"

# --- refusals ------------------------------------------------------------------
out="$work/out"; mkdir -p "$out"
"$M" M9 --run-id t-1 --out "$out" >/dev/null 2>&1; [[ $? == 2 ]] && ok "unknown mutation refused" || bad "unknown mutation"
(unset AWS_PROFILE; "$M" M1 --run-id t-1 --out "$out" >/dev/null 2>&1); [[ $? != 0 ]] && ok "no AWS_PROFILE refused" || bad "no AWS_PROFILE"
echo -e "sg-0lab\tzero-drift-p8-drift-lab\nsg-0two\tzero-drift-p8-other" > "$STUB_GROUPS"
"$M" M1 --run-id t-1 --out "$out" >/dev/null 2>"$work/e"; [[ $? == 2 ]] && grep -q "exactly one" "$work/e" && ok "two lab-tagged groups refused" || bad "two groups"
echo -e "sg-0node\teks-cluster-sg-zdr" > "$STUB_GROUPS"
"$M" M1 --run-id t-1 --out "$out" >/dev/null 2>"$work/e"; [[ $? == 2 ]] && grep -q "not named" "$work/e" && ok "group outside the name prefix refused" || bad "name prefix"
: > "$STUB_GROUPS"
"$M" M1 --run-id t-1 --out "$out" >/dev/null 2>&1; [[ $? == 2 ]] && ok "no lab group refused" || bad "no lab group"
"$O" M1 --run-id t-1 --out "$out" --raw "$root/tmp-raw" >/dev/null 2>"$work/e"; [[ $? == 2 ]] && ok "observe refuses (no group)" || bad "observe no group"
echo -e "sg-0lab\tzero-drift-p8-drift-lab" > "$STUB_GROUPS"
"$O" M1 --run-id t-1 --out "$out" --raw "$root/experiments/raw" >/dev/null 2>"$work/e"; [[ $? == 2 ]] && grep -q "outside the repository" "$work/e" && ok "observe refuses --raw inside the repo" || bad "raw in repo"
rm -rf "$root/experiments/raw" "$root/tmp-raw"

# --- full flows: observe in the background, then mutate ------------------------
for m in M1 M2 M3; do
    rm -f "$STUB_STATE"; out="$work/$m"; raw="$work/raw-$m"
    "$O" "$m" --run-id "t-$m" --out "$out" --raw "$raw" --stop 60 --watch 12 --wait 60 > "$work/obs-$m.txt" 2>&1 &
    pid=$!
    sleep 3
    "$M" "$m" --run-id "t-$m" --out "$out" > "$work/mut-$m.txt" 2>&1 || bad "$m mutate exit $?: $(cat "$work/mut-$m.txt")"
    wait "$pid" || bad "$m observe exit: $(tail -3 "$work/obs-$m.txt")"
    r="$out/result-$m.json"
    if [[ -s "$r" ]]; then
        o="$(jq -r .outcome < "$r" | tr -d '\015')"; d="$(jq -r .detection_source < "$r" | tr -d '\015')"
        [[ "$o" == CORRECTED ]] && ok "$m outcome CORRECTED, detection $d" || bad "$m outcome $o"
        [[ "$(jq -r .t0_utc < "$r" | tr -d '\015')" == "$(jq -r .response_utc < "$out/mutation-$m.json" | tr -d '\015')" ]] \
            && ok "$m t0 = mutation response" || bad "$m t0"
    else
        bad "$m no result: $(tail -3 "$work/obs-$m.txt")"
    fi
    # Nothing that reaches evidence or the terminal holds an AWS ID.
    if grep -E -q 'sgr-|sg-0|vpc-|arn:aws|AKIA|000000000000' "$out"/* "$work/mut-$m.txt" "$work/obs-$m.txt"; then
        bad "$m an AWS ID leaked into --out or the terminal"
    else
        ok "$m no AWS ID in --out or terminal output"
    fi
done

# --- cadence (DRF-98): a correction 2 s after the change is still seen ---------------
# The 07/12 loop ("poll; sleep 5", 7-8 s) missed such a fast correction
# (MUTATION_NOT_OBSERVED, trial 05). The fixed grid polls as soon as the
# mutation file appears, so the changed state is seen before the fake provider heals it.
rm -f "$STUB_STATE"; out="$work/fast"; raw="$work/raw-fast"
STUB_HEAL_AFTER=2 "$O" M3 --run-id t-fast --out "$out" --raw "$raw" --stop 60 --watch 12 --wait 60 > "$work/obs-fast.txt" 2>&1 &
pid=$!
sleep 7   # mutate in the middle of a tick, as in a real trial
STUB_HEAL_AFTER=2 "$M" M3 --run-id t-fast --out "$out" > "$work/mut-fast.txt" 2>&1 || bad "fast mutate: $(cat "$work/mut-fast.txt")"
wait "$pid" || bad "fast observe exit: $(tail -3 "$work/obs-fast.txt")"
r="$out/result-M3.json"
if [[ -s "$r" ]]; then
    o="$(jq -r .outcome < "$r" | tr -d '\015')"
    [[ "$o" == CORRECTED ]] && ok "fast correction (2 s) observed: CORRECTED" || bad "fast correction outcome $o"
    f="$(jq -r .first_poll_after_t0_s < "$r" | tr -d '\015')"
    awk -v f="$f" 'BEGIN { exit !(f != "null" && f < 2) }' && ok "first poll after t0 at ${f}s (< 2 s)" || bad "first poll after t0 at ${f}s"
    g="$(jq -r .poll_gap_max_s < "$r" | tr -d '\015')"
    awk -v g="$g" 'BEGIN { exit !(g != "null" && g <= 6) }' && ok "max poll gap ${g}s (<= 6 s for a 5 s tick)" || bad "max poll gap ${g}s"
else
    bad "fast: no result: $(tail -3 "$work/obs-fast.txt")"
fi

# --- F5 (pilot 09/12): one credential resolution, per-read timing, end bracket ----------
# mutate.sh reads as the injector role (its own session); the observer's reads must never go through the profile.
r="$work/fast/result-M3.json"
if [[ -s "$r" ]]; then
    [[ "$(jq -r .credentials < "$r" | tr -d '\015')" == resolved_once ]] && ok "credentials resolved once for the observation" \
        || bad "credentials mode $(jq -r .credentials < "$r")"
    grep -q '^none ASIAOFFLINEFAKE01' "$STUB_CREDLOG" && ! grep -q '^zdr-offline-stub ' "$STUB_CREDLOG" \
        && ok "every observer read used the resolved session, not the profile's credential_process" \
        || bad "observer reads: $(sort -u "$STUB_CREDLOG" | head -3)"
    b="$(jq -r .end_bracket_s < "$r" | tr -d '\015')"; c="$(jq -r .poll_call_max_s < "$r" | tr -d '\015')"
    awk -v b="$b" -v c="$c" 'BEGIN { exit !(b != "null" && b > 0 && b <= 6 && c != "null" && c >= 0) }' \
        && ok "end bracket ${b}s and slowest read ${c}s recorded" || bad "end bracket $b, slowest read $c"
    [[ -s "$work/raw-fast/poll-timing-M3.tsv" ]] && ok "per-read timing in the raw folder" || bad "no poll-timing file"
    if grep -rqE 'offline-fake-secret|offline-fake-token' "$work/fast" "$work/raw-fast" "$work/obs-fast.txt"; then
        bad "a resolved credential reached a file or the terminal"; else ok "no resolved credential in any file or the terminal"; fi
fi
rm -f "$STUB_STATE" "$STUB_CREDLOG"; out="$work/noexport"; raw="$work/raw-noexport"
STUB_NO_EXPORT=1 STUB_HEAL_AFTER=2 "$O" M3 --run-id t-noexp --out "$out" --raw "$raw" --stop 60 --watch 12 --wait 60 > "$work/obs-noexp.txt" 2>&1 &
pid=$!
sleep 3
STUB_HEAL_AFTER=2 "$M" M3 --run-id t-noexp --out "$out" > "$work/mut-noexp.txt" 2>&1 || bad "no-export mutate: $(cat "$work/mut-noexp.txt")"
wait "$pid" || bad "no-export observe exit: $(tail -3 "$work/obs-noexp.txt")"
if [[ "$(jq -r .credentials < "$out/result-M3.json" 2>/dev/null | tr -d '\015')" == profile \
      && "$(jq -r .outcome < "$out/result-M3.json" | tr -d '\015')" == CORRECTED ]] \
   && grep -q '^zdr-offline-stub none' "$STUB_CREDLOG" && ! grep -q ASIAOFFLINEFAKE01 "$STUB_CREDLOG"; then
    ok "export unavailable: the observer keeps the profile, as before, CORRECTED"
else bad "no-export: $(jq -c '{credentials,outcome}' < "$out/result-M3.json" 2>/dev/null)"; fi

# --- review M1: the mutation returns while a slow poll is running ----------------
# That poll started before t0, so it cannot show the change; the observer must poll again at once instead of
# waiting for the next tick (before the fix the next poll came about 2.5 s later and the 3 s heal hid the change).
rm -f "$STUB_STATE"; out="$work/midpoll"; raw="$work/raw-midpoll"
STUB_READ_DELAY=2.5 STUB_HEAL_AFTER=3 "$O" M3 --run-id t-mid --out "$out" --raw "$raw" --stop 60 --watch 12 --wait 60 > "$work/obs-mid.txt" 2>&1 &
pid=$!
for i in $(seq 1 50); do grep -q 'polling every' "$work/obs-mid.txt" 2>/dev/null && break; sleep 0.1; done
sleep 5.6   # lands inside the second poll (about 5.0-7.5 s)
STUB_HEAL_AFTER=3 "$M" M3 --run-id t-mid --out "$out" > "$work/mut-mid.txt" 2>&1 || bad "mid-poll mutate: $(cat "$work/mut-mid.txt")"
wait "$pid" || bad "mid-poll observe exit: $(tail -3 "$work/obs-mid.txt")"
o="$(jq -r .outcome < "$out/result-M3.json" 2>/dev/null | tr -d '')"
[[ "$o" == CORRECTED ]] && ok "mutation during a slow poll: polled again at once, CORRECTED" || bad "mid-poll outcome ${o:-none}"

# --- undo after an M1 that is not corrected -------------------------------------
rm -f "$STUB_STATE"; out="$work/undo"
"$M" M1 --run-id t-undo --out "$out" >/dev/null 2>&1
"$M" undo --run-id t-undo --out "$out" >/dev/null 2>&1
[[ "$(jq '[.SecurityGroupRules[] | select(.IsEgress|not)] | length' < "$STUB_STATE" | tr -d '\015')" == 1 ]] \
    && ok "undo removes the foreign rule, keeps the declared one" || bad "undo"
"$M" undo --run-id t-undo --out "$out" >/dev/null 2>&1
[[ "$(jq -r .outcome < "$out/mutation-undo.json" | tr -d '\015')" == nothing-to-undo ]] && ok "second undo is a no-op" || bad "undo no-op"

# --- negative: injector on the EKS cluster group --------------------------------
out="$work/neg"
"$M" negative --run-id t-neg --out "$out" >/dev/null 2>&1 \
    && [[ "$(jq -r .outcome < "$out/mutation-negative.json" | tr -d '\015')" == denied ]] \
    && ok "negative: UnauthorizedOperation is a PASS (denied)" || bad "negative denied"
STUB_NODE_ALLOW=1 "$M" negative --run-id t-neg --out "$out" >/dev/null 2>&1
rc=$?
[[ $rc != 0 && "$(jq -r .error_code < "$out/mutation-negative.json" | tr -d '\015')" == NOT_DENIED:DryRunOperation ]] \
    && ok "negative: DryRunOperation (would be allowed) is a FAIL" || bad "negative allowed must fail (rc=$rc)"

if (( fail )); then echo "RESULT: FAIL"; exit 1; fi
echo "RESULT: PASS (offline stubs; the window spike is the real test)"
