#!/usr/bin/env bash
# P8 drift observer (SPEC-P8 P8-T2 B, EXPERIMENT_PLAN §6 H4, DRF-93).
# Start it BEFORE mutate.sh, in a second terminal, with the same --out:
#   AWS_PROFILE=zdr-tf AWS_REGION=us-east-1 experiments/drift/observe.sh M1 --run-id P8-L3-20261203-01-m1 --out <dir>
# It polls the lab group every 5 s (EXPERIMENT_PLAN §6) as the owner's read-only
# session, waits for <out>/mutation-<M>.json from mutate.sh, takes t0 = its
# response_utc.
#
# Cadence (DRF-98, finding of window P8-L3-20261207-01): polls start on a fixed
# clock grid, one tick every 5 s, so the time a poll takes (2-3 s for the AWS CLI)
# no longer adds to the interval (it ran at 7-8 s with "poll; sleep 5"). While it
# waits for the mutation it checks the file every 0.2 s and polls at once when
# the file appears, then re-anchors the grid: the first poll after t0 lands
# within about a second, so a fast correction is not missed between two polls
# (MUTATION_NOT_OBSERVED, trial 05). A poll that overruns its tick is not
# skipped: the next one starts at once. The real cadence is measured from the
# poll times and written to the result (poll_gap_*_s, first_poll_after_t0_s).
#
# Pilot 09/12 (F5): gaps reached 21-45 s, one right after t0. Each poll ran the
# AWS CLI twice, because the zdr-tf profile's credential_process starts a second
# `aws` (likely cause, not proven). The observer now resolves the session once at
# start into its own environment (never printed, gone when it exits) and records
# how long every read takes (raw poll-timing file, poll_call_max_s). The result
# also states end_bracket_s: the time between the last poll still drifted and the
# first poll back in desired state, i.e. how far the true end can lie before end_utc.
#
# After t0 it keeps polling until
#   - the group is back in the desired state AND the watch period (default 300 s)
#     has passed without a repeat correction, or
#   - t0 + stop (600 s) + watch has passed.
# Then it reads the controller events and the provider log window and writes
# <out>/result-<M>.json (alias, UTC time, action and outcome only; safe for
# evidence). Raw files (rule-ID aliases, provider log) go to --raw, which must be
# outside the repository (default ~/zdr-p8-raw/<run-id>).
set -euo pipefail
export MSYS_NO_PATHCONV=1

die() { echo "observe: $*" >&2; exit 2; }
m="${1:-}"; shift || true
[[ "$m" =~ ^(M1|M2|M3)$ ]] || die "usage: observe.sh M1|M2|M3 --run-id ID --out DIR [--raw DIR] [--stop 600] [--watch 300] [--wait 900]"
run_id=""; out=""; raw=""; stop=600; watch=300; wait_max=900; interval=5
while (( $# )); do
    case "$1" in
        --run-id) run_id="${2:?}"; shift 2 ;;
        --out) out="${2:?}"; shift 2 ;;
        --raw) raw="${2:?}"; shift 2 ;;
        --stop) stop="${2:?}"; shift 2 ;;
        --watch) watch="${2:?}"; shift 2 ;;
        --wait) wait_max="${2:?}"; shift 2 ;;
        *) die "unknown argument $1" ;;
    esac
done
[[ "$run_id" =~ ^[A-Za-z0-9][A-Za-z0-9-]{2,60}$ ]] || die "--run-id: letters, digits and hyphens"
[[ -n "$out" ]] || die "--out DIR is required"
for n in "$stop" "$watch" "$wait_max"; do [[ "$n" =~ ^[0-9]+$ ]] || die "--stop/--watch/--wait take seconds"; done
: "${AWS_PROFILE:?export AWS_PROFILE=zdr-tf first}"
: "${AWS_REGION:?export AWS_REGION=us-east-1 first}"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$(cd "$here/../.." && pwd -P)"
# Windows python and jq write CRLF; a CR would stick to rule IDs and credentials
# (P5 DRF-71). pipefail keeps their exit status.
# Windows python needs Windows paths (MSYS_NO_PATHCONV is on for the aws args).
wp() { cygpath -m "$1" 2>/dev/null || printf '%s\n' "$1"; }
ds() { python -I "$(wp "$here/../lib/drift_state.py")" "$@" | tr -d '\015'; }
jq() { command jq "$@" | tr -d '\015'; }
now() { date -u +%Y-%m-%dT%H:%M:%S.%3NZ; }
epoch() { date -u -d "$1" +%s; }
ms() { date -u +%s%3N; }
KCTL=(kubectl --context zdr-eks)

raw="${raw:-$HOME/zdr-p8-raw/$run_id}"
mkdir -p "$out" "$raw"
raw_abs="$(cd "$raw" && pwd -P)"
case "$raw_abs/" in "$repo"/*) die "refused: --raw must be outside the repository" ;; esac
polls="$out/polls-$m.jsonl"; aliases="$raw/aliases-$m.json"; mfile="$out/mutation-$m.json"
: > "$polls"

# The lab group, by tag only (same rule as mutate.sh); its ID stays in this process.
groups="$(timeout 60 aws ec2 describe-security-groups --filters Name=tag:zero-drift.io/lab,Values=drift-sg \
    --query 'SecurityGroups[].[GroupId,GroupName]' --output text </dev/null 2>/dev/null | tr -d '\r')" \
    || die "describe-security-groups failed (MFA expired?)"
[[ "$(grep -c . <<< "$groups")" == 1 ]] || die "refused: expected exactly one lab-tagged group"
read -r sg name <<< "$groups"
[[ "$name" == zero-drift-p8-* ]] || die "refused: the lab-tagged group is not named zero-drift-p8-*"

# One credential resolution for the whole observation (F5). On failure the profile stays in use, as before.
cred_mode=profile
if creds="$(timeout 60 aws configure export-credentials --format env-no-export </dev/null 2>/dev/null | tr -d '\r')"; then
    while IFS='=' read -r k v; do
        case "$k" in AWS_ACCESS_KEY_ID|AWS_SECRET_ACCESS_KEY|AWS_SESSION_TOKEN) [[ -n "$v" ]] && export "$k=$v" ;; esac
    done <<< "$creds"
    [[ -n "${AWS_ACCESS_KEY_ID:-}" && -n "${AWS_SECRET_ACCESS_KEY:-}" ]] && { unset AWS_PROFILE; cred_mode=resolved_once; }
fi
unset creds k v
timing="$raw/poll-timing-$m.tsv"; : > "$timing"

poll_once() {
    local at reply c0 rc=0
    poll_ms="$(ms)"; at="$(now)"; c0="$poll_ms"
    reply="$(timeout 20 aws ec2 describe-security-group-rules --filters "Name=group-id,Values=$sg" \
            --output json </dev/null 2>/dev/null)" || rc=$?
    printf '%s\t%s\t%s\n' "$at" "$(( $(ms) - c0 ))" "$rc" >> "$timing"
    if (( rc == 0 )); then
        ds classify --aliases "$(wp "$aliases")" --at "$at" <<< "$reply" >> "$polls"
    else
        # Recorded, not skipped: summarize marks the trial READ_FAILED, so an unread watch period is never a PASS (review H8).
        jq -cn --arg at "$at" '{at_utc:$at, read_failed:true}' >> "$polls"
        echo "observe: $at poll failed (recorded as read_failed)" >&2
    fi
}

started="$(now)"
echo "observe: $m polling every ${interval}s from $started; waiting for $mfile (max ${wait_max}s)"
t0=""; deadline=""; late=0; poll_ms=0; again=0
tick_ms=$(( interval * 1000 )); next="$(ms)"
while :; do
    poll_once
    nowe="$(date -u +%s)"
    if [[ -z "$t0" ]]; then
        if [[ -s "$mfile" ]]; then
            [[ "$(jq -r .outcome < "$mfile")" == ok ]] || die "mutation did not succeed; nothing to observe (see $mfile)"
            t0="$(jq -r .response_utc < "$mfile")"
            # The mutation returned while this poll was running: that poll started before t0, so poll again now (review M1).
            (( poll_ms < $(date -u -d "$t0" +%s%3N) )) && again=1
            deadline=$(( $(epoch "$t0") + stop + watch ))
            echo "observe: t0 $t0 (mutation response); hard stop at +$(( stop + watch ))s"
        elif (( nowe - $(epoch "$started") > wait_max )); then
            die "no mutation file after ${wait_max}s"
        fi
    else
        s="$(ds summarize --mutation "$m" --t0 "$t0" --stop "$stop" < "$polls" | tr -d '\r')"
        end="$(jq -r '.end_utc // empty' <<< "$s")"
        if [[ -n "$end" ]] && (( nowe >= $(epoch "$end") + watch )); then
            echo "observe: desired since $end, watched ${watch}s"; break
        fi
        (( nowe < deadline )) || { echo "observe: hard stop reached"; break; }
    fi
    # Next tick on the fixed grid. An overrun polls at once (never skips a tick).
    if (( again )); then again=0; next="$(ms)"; continue; fi
    next=$(( next + tick_ms ))
    n="$(ms)"; if (( n > next )); then late=$(( late + 1 )); next="$n"; fi
    while (( $(ms) < next )); do
        # The mutation just returned: poll now and re-anchor the grid on this poll.
        if [[ -z "$t0" && -s "$mfile" ]]; then next="$(ms)"; break; fi
        sleep 0.2
    done
done
(( late == 0 )) || echo "observe: $late poll(s) overran their ${interval}s tick (see poll_gap_max_s)" >&2

# Final summary, controller events, provider log window (raw log stays in --raw).
ds summarize --mutation "$m" --t0 "$t0" --stop "$stop" --interval "$interval" < "$polls" > "$raw/summary-$m.json"
if timeout 60 "${KCTL[@]}" -n zdr-drift-lab get events -o json </dev/null > "$raw/events-raw-$m.json" 2>/dev/null; then
    ds events --since "$t0" < "$raw/events-raw-$m.json" > "$raw/events-$m.json"
else
    echo "observe: cannot read events" >&2; echo '[]' > "$raw/events-$m.json"
fi
if timeout 60 "${KCTL[@]}" -n crossplane-system logs -l pkg.crossplane.io/provider=provider-aws-ec2 \
        --since-time "$t0" --tail=-1 </dev/null > "$raw/provider-$m.log" 2>/dev/null; then
    ds loglines --since "$t0" < "$raw/provider-$m.log" > "$raw/logs-$m.json"
else
    echo "observe: cannot read the provider log" >&2; echo '{}' > "$raw/logs-$m.json"
fi
ds result --summary "$(wp "$raw/summary-$m.json")" --events "$(wp "$raw/events-$m.json")" \
    --logs "$(wp "$raw/logs-$m.json")" --stop "$stop" > "$out/result-$m.json.tmp"
# Slowest AWS read of the whole observation, and how the session was resolved (F5). Timing rows hold no IDs.
cmax="$(awk -F'\t' 'BEGIN{m=0} $2+0 > m {m=$2+0} END{printf "%.3f", m/1000}' "$timing")"
jq --argjson c "$cmax" --arg mode "$cred_mode" '. + {poll_call_max_s: $c, credentials: $mode}' \
    < "$out/result-$m.json.tmp" > "$out/result-$m.json" && rm -f "$out/result-$m.json.tmp"
jq '{mutation, outcome, t0_utc, end_utc, duration_s, end_bracket_s, detection_source, detection_s, repeat_corrections, declared_rule_aliases, polls,
     first_poll_after_t0_s, poll_gap_median_s, poll_gap_max_s, poll_call_max_s, credentials}' \
    < "$out/result-$m.json"
