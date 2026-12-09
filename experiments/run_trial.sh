#!/usr/bin/env bash
# One trial of the campaign (SPEC-P8 P8-T4.1, EXPERIMENT_PLAN §4, §6, §8, §15).
#
#   AWS_PROFILE=zdr-tf AWS_REGION=us-east-1 RUN_ID=<window run id> EXPIRES_AT=... \
#   CAMPAIGN=<id> POSITION=<n in window> [OFFICIAL=1] [WARMUP=1] experiments/run_trial.sh <exp> <trial> [args]
#     h1 N            RAGSandbox  tenant by N (odd tenant-a, even tenant-b, §15.6)
#     h2 N [PAIR]     BatchTrainingJob, same tenants; PAIR = H5 pair id (records the cost arm)
#     h4 N MUT        drift: observe.sh + mutate.sh of the registered mutation (M2 or M3)
#     h6 N            recovery: recover.sh trial (asks the owner twice; run it in the owner's terminal)
#     suite N CONTROL isolation suite, enforced phase; the control file's run_id must be <RUN_ID>-<name>-control
#                     and the suite runs as <RUN_ID>-<name> (pilot 09/12, F1)
#     h5_pair N PAIR KIND
#                     optimized arm of H5 pair PAIR (§15.3, §15.5): the H2 path with the pair recorded. KIND planned
#                     is one of the 20 H2 trials; KIND reserve serves H5 only (experiment H5_RESERVE_OPTIMIZED)
#     baseline_manual N PATH SHEET [PAIR]
#                     manual baseline (§5), PATH rag or batch: preflight, then waits while the owner runs
#                     BASELINE_<PATH>_MANUAL.md and the recorder fills SHEET (BASELINE_INTERACTION_SHEET.md);
#                     when SHEET has T1_utc and result, reads it into the bundle. PAIR: H5 baseline arm (batch)
#
# Before t0 a preflight checks the state class of EXPERIMENT_PLAN §4.2 (cold_request, batch_optimized,
# batch_baseline, drift_clean, recovery_clean); a wrong state stops the trial as SAFETY_ABORT_BEFORE_T0.
# Writes experiments/runs/<CAMPAIGN>/<run_id>/: facts.json, events.jsonl,
# acceptance.json, inventory-before.json, inventory-after.json, then
# `trial.py bundle` adds manifest.json (every §8 field) and hashes.sha256. On an identifier or secret
# hit (THREAT_MODEL T12) the bundle moves to the raw folder and only QUARANTINED.json stays.
# H1 and H2 push the request commit to main (only gitops/requests/, checked
# before the push), ask Argo CD for one normal refresh, and take t0 from the
# first API read that shows the commit (§15.7). Raw reads with IDs stay in
# ~/zdr-p8-raw/<RUN_ID>/<run_id>/ and are never written into the bundle.
set -euo pipefail
export MSYS_NO_PATHCONV=1
jq() { command jq "$@" | tr -d '\r'; }
cd "$(dirname "$0")/.."
REPO="$(pwd -P)"
die() { echo "run_trial: $*" >&2; exit 2; }
exp="${1:-}"; n="${2:-}"; shift 2 || true
[[ "$exp" =~ ^(h1|h2|h4|h6|suite|h5_pair|baseline_manual)$ && "$n" =~ ^[0-9]{1,3}$ ]] || { sed -n 2,20p "$0"; exit 2; }
BL_PATH=""
if [[ $exp == baseline_manual ]]; then
    BL_PATH="${1:-}"; [[ "$BL_PATH" == rag || "$BL_PATH" == batch ]] || die "baseline_manual N rag|batch SHEET [PAIR]"
    [[ -f "${2:-}" ]] || die "baseline_manual: SHEET ${2:-<none>} does not exist (copy the template first)"
    [[ -z "${3:-}" || "$BL_PATH" == batch ]] || die "baseline_manual: a PAIR is a batch baseline arm only (§5.3)"
fi
H5_KIND=""
if [[ $exp == h5_pair ]]; then
    [[ "${1:-}" =~ ^[a-z0-9-]{1,20}$ ]] || die "h5_pair N PAIR planned|reserve (PAIR: lowercase, digits, hyphens)"
    H5_KIND="${2:-}"; [[ "$H5_KIND" == planned || "$H5_KIND" == reserve ]] || die "h5_pair: KIND planned or reserve (§15.3)"
fi
: "${AWS_PROFILE:?}" "${AWS_REGION:?}" "${RUN_ID:?window run id}" "${EXPIRES_AT:?}" "${CAMPAIGN:?campaign id}" "${POSITION:?position in window}"
[[ "$CAMPAIGN" =~ ^[a-z0-9-]{3,40}$ ]] || die "CAMPAIGN: lowercase, digits, hyphens"
K=(kubectl --context zdr-eks)
now() { date -u +%Y-%m-%dT%H:%M:%S.%3NZ; }
since() { echo $(( $(date -u +%s) - $(date -u -d "$1" +%s) )); }
seq3="$(printf %03d "$((10#$n))")"
declare -A SHORT=([h5_pair]=h5 [baseline_manual]=bl)   # run IDs allow [a-z0-9] only (§4.1)
rid="zdr-${SHORT[$exp]:-$exp}-$(date -u +%Y%m%dT%H%M%SZ)-$seq3"
B="$REPO/experiments/runs/$CAMPAIGN/$rid"; RAW="$HOME/zdr-p8-raw/$RUN_ID/$rid"
[[ -e "$B" ]] && die "$B exists (raw evidence is immutable)"
mkdir -p "$B" "$RAW"
tenant=tenant-a; (( 10#$n % 2 == 0 )) && tenant=tenant-b
actions=0

ev() { # TYPE SOURCE STATUS [UTC]; an empty UTC given explicitly is refused, never replaced by now (review H7)
    if (( $# >= 4 )) && [[ -z "$4" || "$4" == null ]]; then echo "run_trial: no time for event $1, not recorded" >&2; return 0; fi
    jq -cn --arg r "$rid" --arg t "$1" --arg s "$2" --arg st "$3" --arg u "${4:-$(now)}" \
        '{schema_version:"1.0", run_id:$r, event_at_utc:$u, event_type:$t, source:$s, status:$st, evidence_ref:"", synthetic:false}' >> "$B/events.jsonl"
    echo "$(date -u +%T)Z  $1  $3"
}
FACTS='{}'
fact() { FACTS="$(jq -c --arg k "$1" --argjson v "$2" '.[$k] = $v' <<< "$FACTS")"; }
CHECKS='{}'; METRICS='{}'
check() { CHECKS="$(jq -c --arg k "$1" --arg v "$2" '.[$k] = $v' <<< "$CHECKS")"; }
metric() { METRICS="$(jq -c --arg k "$1" --argjson v "$2" '.[$k] = $v' <<< "$METRICS")"; }

inventory() { # -> JSON of counts; READ_FAILED is kept as a string, never 0
    local c rag btj
    # A successful read prints its line count (0 for an empty list); a failed read prints "READ_FAILED" (review B1).
    c() { local o; if o="$("$@" 2>/dev/null)"; then grep -c . <<< "$o" || true; else echo '"READ_FAILED"'; fi; }
    # Trial objects (h1-NNN, h2-NNN) apart from the shared docs-qa sandboxes of the allowlist (§4.1, §4.2).
    names() { local o; if o="$("$@" 2>/dev/null)"; then printf '%s\n' "$o"; else echo READ_FAILED; fi; }
    cnt() { [[ "$1" == READ_FAILED ]] && { echo '"READ_FAILED"'; return; }; grep -cE "${2:-.}" <<< "$1" || true; }
    rag="$(names "${K[@]}" get ragsandbox -A -o name)"; btj="$(names "${K[@]}" get batchtrainingjob -A -o name)"
    jq -cn --argjson rag "$(cnt "$rag")" --argjson btj "$(cnt "$btj")" \
        --argjson trag "$(cnt "$rag" '/h1-[0-9]{3}$')" --argjson tbtj "$(cnt "$btj" '/h2-[0-9]{3}$')" \
        --argjson nc "$(c "${K[@]}" get nodeclaims -o name)" \
        --arg ki "$(timeout 60 aws ec2 describe-instances --filters Name=tag-key,Values=karpenter.sh/nodepool \
            Name=instance-state-name,Values=pending,running,stopping,stopped,shutting-down \
            --query 'length(Reservations[].Instances[])' --output text </dev/null 2>/dev/null | tr -d '\r' || echo READ_FAILED)" \
        --arg bi "$(timeout 60 aws ec2 describe-instances --filters Name=tag:zero-drift.io/role,Values=baseline \
            Name=instance-state-name,Values=pending,running,stopping,stopped,shutting-down \
            --query 'length(Reservations[].Instances[])' --output text </dev/null 2>/dev/null | tr -d '\r' || echo READ_FAILED)" \
        --arg at "$(now)" '{at:$at, ragsandboxes:$rag, batchtrainingjobs:$btj, trial_ragsandboxes:$trag,
                            trial_batchtrainingjobs:$tbtj, nodeclaims:$nc, karpenter_instances:$ki, baseline_instances:$bi}'
}

clock_check() { # local clock against an AWS HTTPS Date header (1 s resolution); stop over 2 s
    local d skew
    d="$(curl -sI --max-time 10 https://sts.us-east-1.amazonaws.com | tr -d '\r' | sed -n 's/^[Dd]ate: //p')"
    [[ -n "$d" ]] || die "clock check: no Date header"
    skew=$(( $(date -u +%s) - $(date -u -d "$d" +%s) )); skew=${skew#-}
    fact clock_skew_s "$skew"
    (( skew <= 2 )) || { ABORT_CODE=CLOCK_SKEW_OUT_OF_BOUND; die "clock skew ${skew}s > 2 s (CLOCK_SKEW_OUT_OF_BOUND before t0)"; }
}

source_facts() {
    local dirty=false
    git diff --quiet HEAD -- infra gitops workloads experiments 2>/dev/null || dirty=true
    fact source "$(jq -cn --arg c "$(git rev-parse HEAD)" --argjson d "$dirty" \
        --arg rag "$(grep -m1 -o 'rag-sandbox@sha256:[0-9a-f]\{64\}' gitops/platform/rgd/rag-sandbox.yaml)" \
        --arg bt "$(grep -m1 -o 'batch-training@sha256:[0-9a-f]\{64\}' gitops/platform/rgd/batch-training-job.yaml)" \
        --argjson ch "$(charts)" --argjson pv "$(providers)" \
        '{commit_sha:$c, git_dirty:$d, versions:{"rag-sandbox":$rag, "batch-training":$bt}, charts:$ch, providers:$pv}')"
}
charts() { # chart name -> pinned version, from the Argo CD Applications of the platform
    local f ch v out='{}'
    for f in gitops/platform/apps/*.yaml; do
        [[ -f "$f" ]] || continue
        ch="$(sed -n 's/^ *chart: *//p' "$f" | head -1 | tr -d '\r')"; v="$(sed -n 's/^ *targetRevision: *//p' "$f" | head -1 | tr -d '\r')"
        [[ -n "$ch" ]] && out="$(jq -c --arg k "$ch" --arg v "$v" '.[$k] = $v' <<< "$out")"
    done
    echo "$out"
}
providers() { # Crossplane provider package -> digest
    local l out='{}'
    while read -r l; do
        [[ -n "$l" ]] && out="$(jq -c --arg k "$(sed 's#.*/##; s#@.*##' <<< "$l")" --arg v "${l##*@}" '.[$k] = $v' <<< "$out")"
    done < <(cat gitops/platform/providers/*.yaml gitops/drift-lab/provider/*.yaml 2>/dev/null | sed -n 's/^ *package: *//p' | tr -d '\r')
    echo "$out"
}
kube_version() { # server version (no identifier in it); READ_FAILED when the read fails
    local v; v="$("${K[@]}" version -o json 2>/dev/null | jq -r '.serverVersion.gitVersion // empty' 2>/dev/null || true)"
    echo "${v:-READ_FAILED}"
}
zone_of() { # NODE -> its zone label, or unknown
    local z; z="$("${K[@]}" get node "$1" -o jsonpath='{.metadata.labels.topology\.kubernetes\.io/zone}' 2>/dev/null || true)"
    echo "${z:-unknown}"
}
setenv() { FACTS="$(jq -c --arg k "$1" --arg v "$2" '.environment[$k] = $v' <<< "$FACTS")"; }
input_of() { # FILE -> input_size and input_sha256 into workload (§8 Workload)
    FACTS="$(jq -c --arg h "$(sha256sum "$1" | cut -d' ' -f1)" --argjson n "$(wc -c < "$1" | tr -d ' ')" \
        '.workload.input_sha256 = $h | .workload.input_size = ($n | tostring) + " bytes (request manifest)"' <<< "$FACTS")"
}
deleted() { FACTS="$(jq -c --arg d "$1" '.deleted = ((.deleted // []) + [$d])' <<< "$FACTS")"; }

# --- preflight: state classification of EXPERIMENT_PLAN §4.2, before t0 -----------------------
# A wrong state before t0 makes no official trial (§4.2): the run stops, is kept, and is excluded as
# SAFETY_ABORT_BEFORE_T0 by the exit trap. A failed read is never a PASS.
preflight() {
    local inv="$B/inventory-before.json" cls pf='{}' bad="" v
    pfc() { pf="$(jq -c --arg k "$1" --arg v "$2" '.[$k] = $v' <<< "$pf")"; [[ "$2" == PASS || "$2" == DELEGATED* ]] || bad+=" $1=$2"; }
    zero() { v="$(jq -r ".$1" < "$inv")"; [[ "$v" == 0 ]] && pfc "$2" PASS || pfc "$2" "FAIL:$v"; }
    onmain() { # trial request files on origin/main (the cluster may lag behind Git)
        git fetch -q origin main 2>/dev/null || { echo READ_FAILED; return; }
        git ls-tree --name-only origin/main gitops/requests/ | grep -cE -- '-h[12]-[0-9]{3}\.yaml$' || true
    }
    local pclass="$exp"; [[ $exp == baseline_manual ]] && pclass="bl_$BL_PATH"
    case $pclass in
        h1|suite|bl_rag) cls=cold_request
            zero trial_ragsandboxes no_trial_ragsandbox; zero trial_batchtrainingjobs no_trial_batchtrainingjob
            v="$(onmain)"; [[ "$v" == 0 ]] && pfc no_trial_request_on_main PASS || pfc no_trial_request_on_main "FAIL:$v" ;;
        bl_batch) cls=batch_baseline
            # §4.2, §5.3 step 1: no batch node, no batch request, queue empty, no baseline instance of an earlier run.
            zero trial_batchtrainingjobs no_trial_batchtrainingjob; zero nodeclaims no_batch_nodeclaim
            zero karpenter_instances no_karpenter_instance; zero baseline_instances no_baseline_instance
            v="$(onmain)"; [[ "$v" == 0 ]] && pfc no_trial_request_on_main PASS || pfc no_trial_request_on_main "FAIL:$v"
            v="$(MODE=eks CTX=zdr-eks OUT=/dev/null bash gitops/tests/batch-suite.sh stats 2>/dev/null || echo READ_FAILED)"
            [[ "$v" == "visible=0 inflight=0"* ]] && pfc queue_empty PASS || pfc queue_empty "FAIL:$v" ;;
        h2|h5_pair) cls=batch_optimized
            zero trial_ragsandboxes no_trial_ragsandbox; zero trial_batchtrainingjobs no_trial_batchtrainingjob
            zero nodeclaims no_batch_nodeclaim; zero karpenter_instances no_karpenter_instance
            v="$(onmain)"; [[ "$v" == 0 ]] && pfc no_trial_request_on_main PASS || pfc no_trial_request_on_main "FAIL:$v"
            v="$(MODE=eks CTX=zdr-eks OUT=/dev/null bash gitops/tests/batch-suite.sh stats 2>/dev/null || echo READ_FAILED)"
            [[ "$v" == "visible=0 inflight=0"* ]] && pfc queue_empty PASS || pfc queue_empty "FAIL:$v" ;;
        h4) cls=drift_clean
            bash infra/p8-window/drift-lab.sh status > "$RAW/status-before.txt" 2>&1 || true
            local k l; for k in drift-lab drift-lab-declared; do
                # No line (status failed) is a FAIL, not an exit of the runner under set -e.
                l="$(grep "^$k: " "$RAW/status-before.txt" | tr -d '\r' || true)"
                [[ " ${l#*: } " == *" Ready=True "* && " ${l#*: } " == *" Synced=True "* ]] && pfc "${k}_ready_synced" PASS \
                    || pfc "${k}_ready_synced" "FAIL:${l:-absent}"
            done ;;
        h6) cls=recovery_clean
            # recover.sh refuses to start while a snapshot or instance of an earlier trial exists (SPEC-P8 D5).
            pfc no_recovery_leftovers "DELEGATED:recover.sh SRC_READY" ;;
    esac
    fact preflight "$(jq -cn --arg c "$cls" --argjson p "$pf" --arg r "$([[ -z "$bad" ]] && echo PASS || echo FAIL)" \
        '{state_class:$c, checks:$p, result:$r}')"
    fact preflight_at_utc "\"$(now)\""
    ev preflight harness "clock checked; state $cls $([[ -z "$bad" ]] && echo PASS || echo FAIL)"
    [[ -z "$bad" ]] || { ABORT_CODE=SAFETY_ABORT_BEFORE_T0; die "preflight (§4.2): state $cls not met:$bad"; }
}

# --- request push and Argo CD t0 (H1, H2) -------------------------------------------
# Mixed path (C:/...): git.exe gets it unconverted because MSYS_NO_PATHCONV=1, and bash reads it too. A /c/... path
# made git and bash see two different folders (found by tests/experiments/run_trial_offline.sh).
WT="$(cygpath -m "$HOME/zdr-p8-raw/requests-worktree" 2>/dev/null || echo "$HOME/zdr-p8-raw/requests-worktree")"
push_request() { # MESSAGE ; the worktree holds the change; only gitops/requests/ may differ
    # SPEC-P8 D18: the only direct push to main allowed, and only in a window.
    local files
    [[ "$1" == "trial($rid): "* ]] || die "refused: a request commit message starts with trial($rid)"
    [[ "$RUN_ID" =~ ^P[0-9]+-L3-[0-9]{8}-[0-9]{2}$ ]] || die "refused: RUN_ID is not a window run id (P<n>-L3-<date>-<nn>)"
    # A removal only shrinks the cluster, so it may run after EXPIRES_AT (review H6); a new request may not.
    if [[ "$1" != "trial($rid): remove "* ]]; then
        (( $(date -u -d "$EXPIRES_AT" +%s 2>/dev/null || echo 0) > $(date -u +%s) )) || die "refused: EXPIRES_AT is past or unreadable"
    fi
    files="$(git -C "$WT" status --porcelain | awk '{print $2}')"
    [[ -n "$files" ]] || die "nothing to push"
    grep -qv '^gitops/requests/' <<< "$files" && die "refused: the change touches more than gitops/requests/"
    # Without MSYS_NO_PATHCONV: check.sh hands /c/... paths to Windows Python, which then fails (pilot 09/12, F2).
    (cd "$WT" && env -u MSYS_NO_PATHCONV bash gitops/check.sh >/dev/null 2>&1) || die "gitops/check.sh fails on the request change"
    # Explicit checks: set -e does not reach inside the $(push_request ...) subshell (review M6).
    git -C "$WT" add -A gitops/requests || die "git add failed"
    git -C "$WT" commit -q -m "$1" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" || die "git commit failed"
    git -C "$WT" push -q origin HEAD:main || die "push to main failed"
    git -C "$WT" rev-parse HEAD
}
discard_unpushed() { # untracked trial request files: written by a trial that stopped before its push (pilot 09/12, F3)
    local f
    [[ -d "$WT" ]] || return 0
    git -C "$WT" status --porcelain -- gitops/requests 2>/dev/null | awk '$1 == "??" {print $2}' \
        | grep -E -- '^gitops/requests/[a-z0-9-]+-h[12]-[0-9]{3}\.yaml$' | while read -r f; do
        rm -f -- "$WT/$f" && echo "run_trial: removed unpushed request file $f" >&2
    done || true   # no match is not an error (set -e, pipefail)
}
worktree() {
    if [[ ! -d "$WT" ]]; then git worktree add -q --detach "$WT" origin/main; fi
    git -C "$WT" fetch -q origin main && git -C "$WT" checkout -q --detach origin/main
    # A file that was never pushed is not on main, so removing it changes nothing in Git or in the cluster.
    discard_unpushed
    [[ -z "$(git -C "$WT" status --porcelain)" ]] || die "request worktree is dirty"
}
argo_t0() { # COMMIT TIMEOUT -> t0 events and facts; returns 1 if never seen
    local c=$1 lim=$2 start prev="" r rev ok=0
    start="$(date -u +%s)"
    "${K[@]}" -n argocd annotate app zdr-requests argocd.argoproj.io/refresh=normal --overwrite >/dev/null 2>&1 \
        && actions=$((actions + 1))
    while (( $(date -u +%s) - start < lim )); do
        local at; at="$(now)"
        if r="$("${K[@]}" -n argocd get app zdr-requests -o json 2>/dev/null)"; then
            rev="$(jq -r '.status.sync.revision // ""' <<< "$r")"
            if [[ "$rev" == "$c" ]]; then
                ev t0 argocd "revision first reported" "$at"
                fact t0_source '"argocd_api_read"'; fact argocd_first_seen_read_utc "\"$at\""
                fact argocd_previous_read_utc "$(jq -cn --arg p "$prev" 'if $p == "" then null else $p end')"
                fact argocd_reconciled_at_utc "$(jq -c '.status.reconciledAt // null' <<< "$r")"
                return 0
            fi
            prev="$at"; ok=$((ok + 1))
        else
            echo "run_trial: argo read failed at $at" >&2
        fi
        sleep 5
    done
    fact t0_source '"none"'; fact argocd_reads_ok "$ok"
    # No successful read at all: the start evidence was lost by the collector, not by the system (§15.7, review H4).
    (( ok > 0 )) || fact exclusion_reason_code '"EVIDENCE_PIPELINE_FAILURE"'
    return 1
}
deploy_started() { # COMMIT -> cross-check only (§15.7)
    local r; r="$("${K[@]}" -n argocd get app zdr-requests -o json 2>/dev/null)" || return 0
    fact argocd_deploy_started_at_utc "$(jq -c --arg c "$1" '[.status.history[]? | select(.revision == $c) | .deployStartedAt][0] // .status.operationState.startedAt // null' <<< "$r")"
}

# --- H1 ---------------------------------------------------------------------------------
h1() {
    local name="h1-$seq3" f c t0 ready="" q="" out
    f="gitops/requests/$tenant-$name.yaml"
    fact experiment_id '"H1_RAG_PROVISIONING"'
    fact workload "$(jq -cn '{blueprint:"RAGSandbox", profile_id:"rag-docs-v1", instance_type:"m6i.large", capacity_type:"on-demand"}')"
    "${K[@]}" -n "$tenant" get ragsandbox "$name" -o name >/dev/null 2>&1 && die "request $tenant/$name already exists (cold_request violated)"
    worktree
    printf 'apiVersion: kro.run/v1alpha1\nkind: RAGSandbox\nmetadata:\n  name: %s\n  namespace: %s\nspec:\n  bootstrapAttempt: 0\n' "$name" "$tenant" > "$WT/$f"
    input_of "$WT/$f"
    c="$(push_request "trial($rid): request $tenant/$name")"
    REQ_FILE="$f"; REQ_KIND=ragsandbox; REQ_NAME="$name"
    fact request_pushed_at_utc "\"$(now)\""; ev request_pushed git pushed
    if ! argo_t0 "$c" 900; then check argocd_seen FAIL; h1_cleanup; return; fi
    t0="$(jq -r .argocd_first_seen_read_utc <<< "$FACTS")"
    while (( $(since "$t0") < 900 )); do
        if [[ -z "$ready" ]]; then
            local st av
            st="$("${K[@]}" -n "$tenant" get ragsandbox "$name" -o jsonpath='{.status.state}' 2>/dev/null || true)"
            av="$("${K[@]}" -n "$tenant" get deploy "rag-$name" -o jsonpath='{.status.availableReplicas}' 2>/dev/null || true)"
            if [[ "$st" == ACTIVE && "${av:-0}" -ge 1 ]]; then
                ready="$(now)"; ev app_ready kubernetes "ACTIVE, available=$av" "$ready"
                local pn; pn="$("${K[@]}" -n "$tenant" get pods -o jsonpath='{range .items[*]}{.metadata.name} {.spec.nodeName}{"\n"}{end}' 2>/dev/null | awk -v p="rag-$name-" 'index($1, p) == 1 {print $2; exit}')"
                setenv az "$( [[ -n "$pn" ]] && zone_of "$pn" || echo unknown)"
            fi
        else
            out="$(bash infra/p4-window/window.sh probe sandbox "$tenant" "$name" 2>&1 || true)"
            actions=$((actions + 1))
            if grep -q 'RESULT: PASS' <<< "$out"; then q="$(now)"; ev db_query_pass probe "independent probe PASS" "$q"; break; fi
            echo "$out" | sed -E 's/[0-9]{12}/X/g' | tail -3 >> "$RAW/probe-failures.txt"
        fi
        sleep 5
    done
    deploy_started "$c"
    check argocd_seen PASS
    [[ -n "$ready" ]] && check app_ready PASS || check app_ready FAIL
    [[ -n "$q" ]] && check db_query PASS || check db_query FAIL
    if [[ -n "$ready" && -n "$q" ]]; then
        ev end harness "later of app_ready and db_query_pass" "$( [[ "$q" > "$ready" ]] && echo "$q" || echo "$ready")"
    fi
    h1_cleanup
}
# Remove the request in Git (§4.1). The exit trap calls this too when a trial dies after the push.
remove_request() {
    [[ -n "$REQ_FILE" ]] || return 0
    worktree; git -C "$WT" rm -q "$REQ_FILE" || return 1
    push_request "trial($rid): remove $tenant/$REQ_NAME" >/dev/null || return 1
    REQ_FILE=""; actions=$((actions + 1))
    "${K[@]}" -n argocd annotate app zdr-requests argocd.argoproj.io/refresh=normal --overwrite >/dev/null 2>&1 || true
}
# Wait until the request object is gone: a successful read with no object, never a failed read (review H1).
wait_gone() { # KIND NAME TRIES
    local i o; for i in $(seq 1 "$3"); do
        if o="$("${K[@]}" -n "$tenant" get "$1" "$2" --ignore-not-found -o name 2>/dev/null)" && [[ -z "$o" ]]; then return 0; fi
        sleep 5; done; return 1
}
h1_cleanup() { # Then wait for prune, then the platform cleanup Job.
    local name="h1-$seq3"
    remove_request || { check cleanup "FAIL:remove_push"; return; }
    wait_gone ragsandbox "$name" 60 || echo "run_trial: ragsandbox $tenant/$name not confirmed gone" >&2
    deleted "request ragsandbox $tenant/$name (Git, pruned by Argo CD)"
    if bash infra/p4-window/window.sh cleanup "$tenant" "$name" > "$RAW/cleanup.log" 2>&1; then
        deleted "P4 cleanup Job $tenant/$name (sandbox database and role)"
        ev cleanup_done harness "request pruned, cleanup Job complete"; check cleanup PASS
    else check cleanup FAIL; fi
}

# --- H2 ---------------------------------------------------------------------------------
s3keys() { # BUCKET PREFIX -> key<TAB>LastModified, or READ_FAILED
    local o; o="$(timeout 60 aws s3api list-objects-v2 --bucket "$1" --prefix "$2" --output json </dev/null 2>/dev/null)" || { echo READ_FAILED; return; }
    jq -r --arg p "$2" '(.Contents // [])[] | "\(.Key | ltrimstr($p))\t\(.LastModified)"' <<< "$o"
}
h2() {
    local pair="${1:-}" name="h2-$seq3" f c t0 bucket pfx ks started="" job="" node="" pid="" cap="" itype="" done_at=""
    f="gitops/requests/$tenant-$name.yaml"; bucket="zero-drift-batch-$tenant-$name"; pfx="runs/$name/1/"
    fact experiment_id "\"${EXP_ID[$exp]}\""
    [[ -n "$pair" ]] && { fact h5_pair_id "\"$pair\""; fact h5_pair_kind "\"${H5_KIND:-planned}\""; }
    # Queue empty, no batch request and no batch node: checked by preflight (§4.2 batch_optimized, D3).
    worktree
    printf 'apiVersion: kro.run/v1alpha1\nkind: BatchTrainingJob\nmetadata:\n  name: %s\n  namespace: %s\nspec:\n  steps: 300\n  runAttempt: 1\n  failProfile: normal\n' "$name" "$tenant" > "$WT/$f"
    input_of "$WT/$f"
    c="$(push_request "trial($rid): request $tenant/$name")"
    REQ_FILE="$f"; REQ_KIND=batchtrainingjob; REQ_NAME="$name"
    fact request_pushed_at_utc "\"$(now)\""; ev request_pushed git pushed
    if ! argo_t0 "$c" 1800; then check argocd_seen FAIL; h2_cleanup; return; fi
    t0="$(jq -r .argocd_first_seen_read_utc <<< "$FACTS")"; check argocd_seen PASS
    : > "$RAW/claims.txt"
    while (( $(since "$t0") < 4500 )); do
        local nc p
        nc="$("${K[@]}" get nodeclaims -o json 2>/dev/null || true)"
        [[ -n "$nc" ]] && jq -r '.items[] | "\(.metadata.name)\t\(.metadata.creationTimestamp)\t\(.status.providerID // "")"' <<< "$nc" >> "$RAW/claims.txt"
        if [[ -z "$job" ]] && "${K[@]}" -n "$tenant" get jobs -l "scaledjob.keda.sh/name=batch-$name" -o name 2>/dev/null | grep -q .; then
            job="$(now)"; ev job_created kubernetes "KEDA Job"; fi
        if [[ -z "$node" ]]; then
            p="$("${K[@]}" -n "$tenant" get pods -l "app.kubernetes.io/name=batch-train,batch.zero-drift.io/request=$name" --field-selector=status.phase=Running -o jsonpath='{.items[0].spec.nodeName}' 2>/dev/null || true)"
            if [[ -n "$p" ]]; then
                node="$p"
                # jsonpath prints no final newline, so read from a here-string, never from < <(...) (review B2).
                local nl az; nl="$("${K[@]}" get node "$node" -o jsonpath='{.metadata.labels.karpenter\.sh/capacity-type} {.metadata.labels.node\.kubernetes\.io/instance-type} {.metadata.labels.topology\.kubernetes\.io/zone}' 2>/dev/null)" || nl="READ_FAILED READ_FAILED READ_FAILED"
                read -r cap itype az <<< "$nl" || true
                setenv az "${az:-unknown}"
                pid="$("${K[@]}" get node "$node" -o jsonpath='{.spec.providerID}' 2>/dev/null || true)"
                ev pod_running kubernetes "capacity=$cap type=$itype"
            fi
        fi
        if [[ -z "$started" ]]; then
            ks="$(s3keys "$bucket" "$pfx")"
            local m; m="$(awk -F'\t' '$1=="TRAINING_STARTED"{print $2}' <<< "$ks")"
            if [[ -n "$m" ]]; then started="$(date -u -d "$m" +%Y-%m-%dT%H:%M:%SZ)"; ev end workload "TRAINING_STARTED marker (S3 LastModified)" "$started"; fi
        fi
        local cond; cond="$("${K[@]}" -n "$tenant" get jobs -l "scaledjob.keda.sh/name=batch-$name" -o jsonpath='{range .items[*]}{.status.conditions[?(@.status=="True")].type}{" "}{end}' 2>/dev/null || true)"
        if [[ "$cond" == *Complete* ]]; then
            done_at="$("${K[@]}" -n "$tenant" get jobs -l "scaledjob.keda.sh/name=batch-$name" -o jsonpath='{.items[0].status.completionTime}' 2>/dev/null || true)"
            if [[ -n "$done_at" ]]; then
                # The marker can land between the S3 read and this read (review M4): read it once more.
                if [[ -z "$started" ]]; then
                    local m2; m2="$(awk -F'\t' '$1=="TRAINING_STARTED"{print $2}' <<< "$(s3keys "$bucket" "$pfx")")"
                    [[ -n "$m2" ]] && { started="$(date -u -d "$m2" +%Y-%m-%dT%H:%M:%SZ)"; ev end workload "TRAINING_STARTED marker (S3 LastModified)" "$started"; }
                fi
                ev job_complete kubernetes Complete "$done_at"; break
            fi
        fi
        [[ "$cond" == *Failed* ]] && { ev job_failed kubernetes Failed; break; }
        sleep 5
    done
    deploy_started "$c"
    [[ -n "$started" ]] && check training_started PASS || check training_started FAIL
    [[ -n "$done_at" ]] && check job_complete PASS || check job_complete FAIL
    [[ -n "$node" ]] && check karpenter_node PASS || check karpenter_node FAIL
    # H5 cost arm (§6, §15.5): the workload must complete within 2,700 s of t0; the pair table reads this metric.
    [[ -n "$pair" && -n "$done_at" ]] && metric h5_workload_s "$(( $(date -u -d "$done_at" +%s) - $(date -u -d "$t0" +%s) ))"
    fact capacity_type "\"${cap:-unknown}\""
    FACTS="$(jq -c --arg c "${cap:-unknown}" --arg t "${itype:-unknown}" '.workload += {blueprint:"BatchTrainingJob", profile_id:"batch-cpu-small-v1", instance_type:$t, capacity_type:$c, idle_window_seconds:0}' <<< "$FACTS")"
    ks="$(s3keys "$bucket" "$pfx")"
    local miss=""; for k in TRAINING_STARTED SUCCEEDED MESSAGE_DELETED; do grep -q "^$k	" <<< "$ks" || miss+=" $k"; done
    [[ -z "$miss" && "$(grep -c '^artifact/' <<< "$ks" || true)" == 1 ]] && check markers_and_one_artifact PASS || check markers_and_one_artifact "FAIL:$miss"
    # Node scale-down (§15.4): latest of Pod gone, Node gone, instance terminated; 1,800 s.
    if [[ -n "$done_at" && -n "$node" ]]; then
        # Each "gone" needs a successful read that shows it gone; a failed read never counts (review B3, H1).
        local iid="${pid##*/}" pg="" ng="" eg="" o sd
        while (( $(since "$done_at") <= 1800 )); do
            [[ -z "$pg" ]] && o="$("${K[@]}" -n "$tenant" get pods -l "batch.zero-drift.io/request=$name" -o name 2>/dev/null)" && [[ -z "$o" ]] && pg="$(now)"
            [[ -z "$ng" ]] && o="$("${K[@]}" get node "$node" --ignore-not-found -o name 2>/dev/null)" && [[ -z "$o" ]] && ng="$(now)"
            [[ -z "$eg" && "$iid" =~ ^i-[0-9a-f]+$ ]] && o="$(timeout 30 aws ec2 describe-instances --instance-ids "$iid" --query 'Reservations[0].Instances[0].State.Name' --output text </dev/null 2>/dev/null | tr -d '\r')" && [[ "$o" == terminated ]] && eg="$(now)"
            [[ -n "$pg" && -n "$ng" && -n "$eg" ]] && break
            sleep 5
        done
        if [[ -n "$pg" && -n "$ng" && -n "$eg" ]]; then
            local last; last="$(printf '%s\n' "$pg" "$ng" "$eg" | sort | tail -1)"
            sd=$(( $(date -u -d "$last" +%s) - $(date -u -d "$done_at" +%s) ))
            ev scale_down_end harness "pod, node and instance gone" "$last"
            metric scale_down_s "$sd"
            # §6, §15.4: the limit is 1,800 s from Job completion (review H2).
            (( sd <= 1800 )) && check scale_down PASS || check scale_down "FAIL:${sd}s>1800"
        else check scale_down FAIL; fi
        [[ -n "$pair" ]] && h2_cost "$t0" "$iid"
    fi
    h2_cleanup
}
h2_cleanup() {
    local name="h2-$seq3"
    remove_request || { check cleanup "FAIL:remove_push"; return; }
    wait_gone batchtrainingjob "$name" 60 || echo "run_trial: batchtrainingjob $tenant/$name not confirmed gone" >&2
    wait_gone scaledjob "batch-$name" 24 || echo "run_trial: scaledjob $tenant/batch-$name not confirmed gone" >&2
    deleted "request batchtrainingjob $tenant/$name (Git, pruned by Argo CD)"
    if bash infra/p6-window/window.sh cleanup "$tenant" "$name" > "$RAW/cleanup.log" 2>&1; then
        deleted "P6 cleanup Job $tenant/$name (queue messages and run prefix)"
        ev cleanup_done harness "request pruned, cleanup Job complete"; check cleanup PASS
    else check cleanup FAIL; fi
}
h2_cost() { # T0 INSTANCE — §15.2: claim list and EC2 list compared as sets before any alias
    local start=$1 end claims ec2 c
    end="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    claims="$(cut -f3 "$RAW/claims.txt" | sed -n 's#.*/\(i-[0-9a-f]*\)$#\1#p' | sort -u)"
    ec2="$(timeout 60 aws ec2 describe-instances --filters Name=tag-key,Values=karpenter.sh/nodepool --output json </dev/null 2>/dev/null \
        | jq -r --arg s "$start" --arg e "$end" '.Reservations[].Instances[] | select(.LaunchTime <= $e) | select((.LaunchTime|sub("\\+00:00$";"Z")) >= ($s|sub("\\.[0-9]+Z$";"Z"))) | .InstanceId' | sort -u)" || ec2="READ_FAILED"
    if [[ -n "$claims" && "$claims" == "$ec2" ]]; then fact cost_attribution '"MATCHED"'; else fact cost_attribution '"UNATTRIBUTED"'; fi
    unset claims ec2
    if bash experiments/lib/collect_timeline.sh --context zdr-eks --start "${start%.*}Z" --end "$end" --run-id "$rid" \
            --out "$B/cost" --arm optimized --pair-id "$(jq -r .h5_pair_id <<< "$FACTS")" --roles batch > "$RAW/collect.log" 2>&1 \
       && c="$(python -I experiments/lib/cost_calc.py run "$(cygpath -m "$B/cost/cost/cost_input.json" 2>/dev/null || echo "$B/cost/cost/cost_input.json")" 2>>"$RAW/collect.log")"; then
        fact cost "$(jq -c '{variable_compute_usd_gross: (.variable_compute_usd // .run.variable_compute_usd), billing_status: "PENDING", source: "cost_calc.py"}' <<< "$c")"
    else
        fact cost '{"variable_compute_usd_gross": null, "billing_status": "PENDING", "source": "cost_calc refused"}'
    fi
}

# --- H5 optimized arm ------------------------------------------------------------------------
# The H2 path with the pair recorded (§15.5). A planned pair's arm is one of the 20 H2 trials (experiment
# H2_BATCH_READINESS); a reserve pair's arm serves H5 only and is kept out of the H2/H3 sample (§15.3).
# N is the batch request number from the run plan: a reserve arm takes a number no H2 trial uses.
h5_pair() { h2 "$1"; }

# --- manual baseline (sheet intake) ------------------------------------------------------------
# EXPERIMENT_PLAN §5: the owner types the runbook; the recorder fills the sheet (BASELINE_INTERACTION_SHEET.md).
# This runner does the preflight before the owner starts, waits for the sheet to be closed (T1_utc and result),
# then turns it into events, checks of the §5.4 stop rules and the interaction counts. Every time comes from the
# sheet (source "operator"); the runner adds its own inventory before and after, and for an H5 baseline arm the
# cost of the instance the runbook launched (§15.2).
sheet_kv() { sed -n "s/^$1: *//p" "$SHEET" | head -1 | tr -d '\r' | sed 's/[[:space:]]*$//'; }
utc_ok() { [[ "$1" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]]; }
gap() { # A B -> B - A in seconds, empty if either time is missing
    utc_ok "$1" && utc_ok "$2" && echo $(( $(date -u -d "$2" +%s) - $(date -u -d "$1" +%s) )) || true
}
within() { # NAME SECONDS LIMIT  (§5.4: over the limit is a failed run, not an exclusion)
    if [[ -z "$2" ]]; then check "$1" "FAIL:time missing"; elif (( $2 <= $3 )); then check "$1" PASS; else check "$1" "FAIL:${2}s>${3}s"; fi
}
baseline_manual() {
    local path="$1" pair="${3:-}" t0 t1 v waited=0 lim
    SHEET="$2"
    fact experiment_id "\"${EXP_ID[$exp]}\""
    if [[ $path == batch ]]; then
        # blueprint manual-baseline: the pair table reads it as the baseline arm (trial.py pair_rows).
        fact workload '{"blueprint":"manual-baseline","profile_id":"batch-cpu-small-v1","instance_type":"m5.large","capacity_type":"on-demand","idle_window_seconds":1800}'
        lim=9900   # §5.4: readiness 3,600 + workload 2,700 + idle 1,800 + teardown 1,800
    else
        fact workload '{"blueprint":"manual-baseline-rag","profile_id":"rag-docs-v1","instance_type":"m6i.large","capacity_type":"on-demand"}'
        lim=5400   # §5.4 manual_rag_timeout_seconds
    fi
    [[ -n "$pair" ]] && { fact h5_pair_id "\"$pair\""; fact h5_pair_kind '"planned"'; }
    echo "$(date -u +%T)Z  READY  preflight PASS: the owner starts step 1 of BASELINE_${path^^}_MANUAL.md now"
    # Wait for the recorder to close the sheet. Passive: the owner's terminal does the work.
    until [[ -n "$(sheet_kv T1_utc)" && "$(sheet_kv result)" =~ ^(PASS|FAILED) ]]; do
        (( waited > lim + 1800 )) && break
        sleep 10; waited=$((waited + 10))
    done
    cp "$SHEET" "$B/interactions.md"
    t0="$(sheet_kv T0_utc)"; t1="$(sheet_kv T1_utc)"
    v="$(sheet_kv baseline_run_id)"
    [[ "$v" =~ ^BL-(BATCH|RAG)-[0-9]{8}T[0-9]{6}Z$ ]] && fact baseline_runbook_run_id "\"$v\"" || check sheet_run_id "FAIL:${v:-missing}"
    v="$(sheet_kv tenant)"; [[ "$v" == tenant-a || "$v" == tenant-b ]] && { fact tenant_alias "\"$v\""; setenv tenant_alias "$v"; }
    sheet_rows
    if ! utc_ok "$t0"; then
        # No start time: with no recorded step the baseline never started; with steps, the start evidence is lost.
        check sheet_t0 "FAIL:${t0:-missing}"; fact safety_abort true
        if (( $(jq .manual_interactions <<< "$FACTS") > 0 )); then fact exclusion_reason_code '"EVIDENCE_PIPELINE_FAILURE"'
        else fact exclusion_reason_code '"SAFETY_ABORT_BEFORE_T0"'; fi
        return 0
    fi
    # The baseline starts after the state check, never before it (§4.2): otherwise the run is not a trial.
    if [[ "$t0" < "$(jq -r .preflight_at_utc <<< "$FACTS" | cut -c1-19)Z" ]]; then
        fact exclusion_reason_code '"OPERATOR_PROTOCOL_VIOLATION"'; echo "run_trial: T0_utc is before the preflight" >&2
    fi
    ev t0 operator "step 1 started (sheet)" "$t0"
    [[ "$(sheet_kv result)" == PASS ]] && check sheet_result PASS || check sheet_result "FAIL:$(sheet_kv result)"
    if [[ $path == batch ]]; then baseline_batch "$t0" "$t1"; else baseline_rag "$t0" "$t1"; fi
    if utc_ok "$t1"; then ev cleanup_done operator "inventory clean (sheet)" "$t1"; fi
    v="$(sheet_kv inventory_after)"; [[ "$v" =~ ^0\ 0$ ]] && check sheet_inventory_clean PASS || check sheet_inventory_clean "FAIL:${v:-missing}"
    deleted "manual baseline resources of the runbook (removed by the owner, step 7)"
    [[ -n "$pair" ]] && utc_ok "$t1" && baseline_cost "$t0" "$t1"
    return 0
}
sheet_rows() { # the table rows: | # | UTC | step | action | interactions | commands | automated | wait (s) | error |
    # Columns are read from the right, so a "|" inside the action text cannot shift the numbers.
    local r; r="$(tr -d '\r' < "$SHEET" | awk -F'|' '$2 ~ /^ *[0-9]+ *$/ && NF >= 10 {
            i += $(NF-5); c += $(NF-4); a += $(NF-3); w += $(NF-2); e += ($(NF-1) ~ /[^ ]/); n++ }
        END { printf "{\"rows\":%d,\"i\":%d,\"c\":%d,\"a\":%d,\"w\":%d,\"e\":%d}", n, i, c, a, w, e }')"
    (( $(jq .i <<< "$r") > 0 )) && check sheet_rows PASS || check sheet_rows "FAIL:no interaction recorded"
    fact manual_interactions "$(jq .i <<< "$r")"; fact commands_count "$(jq .c <<< "$r")"
    fact automated_actions_count "$(jq .a <<< "$r")"; fact wait_seconds "$(jq .w <<< "$r")"
    fact errors_count "$(jq .e <<< "$r")"
}
baseline_batch() { # T0 T1 — §5.3 steps 2-7, §5.4 stop rules
    local t0=$1 t1=$2 nr jc js jd is ie v
    nr="$(sheet_kv node_ready_utc)"; jc="$(sheet_kv job_created_utc)"; js="$(sheet_kv training_started_utc)"
    jd="$(sheet_kv job_complete_utc)"; is="$(sheet_kv idle_start_utc)"; ie="$(sheet_kv idle_end_utc)"
    utc_ok "$nr" && ev node_ready operator "baseline node Ready (sheet)" "$nr"
    utc_ok "$js" && ev training_started operator "TRAINING_STARTED marker (sheet)" "$js"
    utc_ok "$jd" && ev job_complete operator "Job complete (sheet)" "$jd"
    within readiness_3600 "$(gap "$t0" "$nr")" 3600
    within workload_2700 "$(gap "$jc" "$jd")" 2700
    v="$(gap "$is" "$ie")"; [[ -n "$v" ]] && (( v >= 1800 )) && check idle_window_1800 PASS || check idle_window_1800 "FAIL:${v:-missing}s"
    within teardown_1800 "$(gap "$ie" "$t1")" 1800
    v="$(sheet_kv markers)"; [[ "$v" == 5 ]] && check markers_5 PASS || check markers_5 "FAIL:${v:-missing}"
    v="$(sheet_kv checkpoints)"; [[ "$v" =~ ^[0-9]+$ ]] && (( v >= 1 )) && check checkpoints PASS || check checkpoints "FAIL:${v:-missing}"
    v="$(sheet_kv queue_after)"; [[ "$v" =~ ^0\ 0$ ]] && check queue_after_empty PASS || check queue_after_empty "FAIL:${v:-missing}"
    [[ -n "$jd" ]] && metric h5_workload_s "$(gap "$jc" "$jd")"
    # The H5 cost arm ends when the cost window closes: the inventory is clean after the idle window (§6).
    utc_ok "$t1" && ev end operator "cost window closed: instance terminated, inventory clean (sheet)" "$t1"
    return 0
}
baseline_rag() { # T0 T1 — §5.2: end is the later of readiness and the DB query
    local t0=$1 t1=$2 rd dq
    rd="$(sheet_kv ready_utc)"; dq="$(sheet_kv db_query_pass_utc)"
    utc_ok "$rd" && { ev app_ready operator "readiness pass (sheet)" "$rd"; check app_ready PASS; } || check app_ready FAIL
    utc_ok "$dq" && { ev db_query_pass operator "independent DB query pass (sheet)" "$dq"; check db_query PASS; } || check db_query FAIL
    if utc_ok "$rd" && utc_ok "$dq"; then ev end operator "later of readiness and DB query" "$( [[ "$dq" > "$rd" ]] && echo "$dq" || echo "$rd")"; fi
    return 0
}
baseline_cost() { # T0 T1 — §15.2: the runbook's instance (RunId tag) and the baseline-role EC2 list, as sets
    local start=$1 end=$2 blr claims ec2 c
    blr="$(jq -r '.baseline_runbook_run_id // empty' <<< "$FACTS")"
    claims="$(timeout 60 aws ec2 describe-instances --filters "Name=tag:RunId,Values=$blr" --output json </dev/null 2>/dev/null \
        | jq -r '.Reservations[].Instances[].InstanceId' | sort -u)" || claims="READ_FAILED"
    ec2="$(timeout 60 aws ec2 describe-instances --filters Name=tag:zero-drift.io/role,Values=baseline --output json </dev/null 2>/dev/null \
        | jq -r --arg s "$start" --arg e "$end" '.Reservations[].Instances[] | select((.LaunchTime|sub("\\+00:00$";"Z")) >= $s and .LaunchTime <= $e) | .InstanceId' | sort -u)" || ec2="READ_FAILED"
    # Two failed reads are equal strings, never a match.
    if [[ -n "$blr" && -n "$claims" && "$claims" != READ_FAILED && "$claims" == "$ec2" ]]; then fact cost_attribution '"MATCHED"'
    else fact cost_attribution '"UNATTRIBUTED"'; fi
    unset claims ec2
    if bash experiments/lib/collect_timeline.sh --context zdr-eks --start "$start" --end "$end" --run-id "$rid" \
            --out "$B/cost" --arm baseline --pair-id "$(jq -r .h5_pair_id <<< "$FACTS")" --roles baseline > "$RAW/collect.log" 2>&1 \
       && c="$(python -I experiments/lib/cost_calc.py run "$(cygpath -m "$B/cost/cost/cost_input.json" 2>/dev/null || echo "$B/cost/cost/cost_input.json")" 2>>"$RAW/collect.log")"; then
        fact cost "$(jq -c '{variable_compute_usd_gross: (.variable_compute_usd // .run.variable_compute_usd), billing_status: "PENDING", source: "cost_calc.py"}' <<< "$c")"
    else
        fact cost '{"variable_compute_usd_gross": null, "billing_status": "PENDING", "source": "cost_calc refused"}'
    fi
}

# --- H4 ---------------------------------------------------------------------------------
h4() {
    local mut="${1:?h4 N M2|M3}" res
    [[ "$mut" =~ ^M[123]$ ]] || die "mutation M1, M2 or M3"
    # §15.1 registers M3 only for the official H4 sample (review H9).
    [[ "${OFFICIAL:-0}" != 1 || "$mut" == M3 ]] || die "official H4 trials use M3 only (EXPERIMENT_PLAN §15.1)"
    fact experiment_id '"H4_DRIFT_REMEDIATION"'; fact provider_poll_interval_s 60
    fact workload "$(jq -cn --arg m "$mut" '{blueprint:"drift-lab", profile_id:("sg-" + $m)}')"
    bash experiments/drift/observe.sh "$mut" --run-id "${rid//_/-}" --out "$B/drift" --raw "$RAW" > "$RAW/observe.log" 2>&1 &
    local obs=$! i
    for i in $(seq 1 24); do grep -q 'polling every' "$RAW/observe.log" 2>/dev/null && break; sleep 5; done
    grep -q 'polling every' "$RAW/observe.log" || { kill $obs 2>/dev/null; die "observer did not start (see $RAW/observe.log)"; }
    bash experiments/drift/mutate.sh "$mut" --run-id "${rid//_/-}" --out "$B/drift" > "$RAW/mutate.log" 2>&1 || { kill $obs 2>/dev/null; die "mutation failed (see $RAW/mutate.log)"; }
    actions=$((actions + 1))
    wait $obs || true
    res="$B/drift/result-$mut.json"; [[ -s "$res" ]] || die "observer wrote no result"
    ev t0 aws "mutation acknowledged" "$(jq -r .t0_utc < "$res")"
    local det; det="$(jq -r '.detection_utc // empty' < "$res")"
    [[ -n "$det" ]] && ev detected aws "$(jq -r '.detection_source // "first evidence of detection"' < "$res")" "$det"
    local outcome; outcome="$(jq -r .outcome < "$res")"
    if [[ "$outcome" == CORRECTED ]]; then
        ev end aws "declared rule back, valid rules kept" "$(jq -r .end_utc < "$res")"; check remediated PASS
    elif [[ "$outcome" == MUTATION_NOT_OBSERVED || "$outcome" == READ_FAILED ]]; then
        # No poll saw the changed state: the end evidence was lost by the collector, not by the
        # system under test (§11.2 EVIDENCE_PIPELINE_FAILURE). Kept, excluded, never timed; run a make-up.
        fact exclusion_reason_code '"EVIDENCE_PIPELINE_FAILURE"'; check remediated "FAIL:$outcome"
        echo "trial: $outcome -> EXCLUDED (EVIDENCE_PIPELINE_FAILURE); run a make-up trial" >&2
    else check remediated "FAIL:$outcome"; fi
    [[ "$(jq -r '.repeat_corrections // 0' < "$res")" == 0 ]] && check no_loop PASS || check no_loop FAIL
    fact remediation_count "$(jq -c --arg o "$outcome" '(if $o == "CORRECTED" then 1 else 0 end) + (.repeat_corrections // 0)' < "$res")"
    metric detection_s "$(jq -c '.detection_s // null' < "$res")"
    metric first_poll_after_t0_s "$(jq -c '.first_poll_after_t0_s // null' < "$res")"
    metric poll_gap_max_s "$(jq -c '.poll_gap_max_s // null' < "$res")"
    # Pilot 09/12, F5: the uncertainty of the measured end and the slowest AWS read, next to the cadence.
    metric end_bracket_s "$(jq -c '.end_bracket_s // null' < "$res")"
    metric poll_call_max_s "$(jq -c '.poll_call_max_s // null' < "$res")"
    bash infra/p8-window/drift-lab.sh status > "$RAW/status-after.txt" 2>&1 || true
    # Read each condition by name: the order of Ready and Synced is not fixed (07/12 finding 2).
    local lab; lab="$(grep '^drift-lab-declared: ' "$RAW/status-after.txt" | tr -d '\r' || true)"
    if [[ " ${lab#*: } " == *" Ready=True "* && " ${lab#*: } " == *" Synced=True "* ]]; then
        ev cleanup_done harness "lab Ready and Synced"; check drift_clean_after PASS
    else check drift_clean_after FAIL; fi
}

# --- H6 ---------------------------------------------------------------------------------
h6() {
    local r
    fact experiment_id '"H6_RECOVERY"'; fact secret_reload_seconds 5
    fact workload '{"blueprint":"recovery-lab","profile_id":"rds-snapshot-restore-v1","instance_type":"db.t4g.micro","storage":"gp3"}'
    OUT="$RAW/.." bash experiments/recovery/recover.sh trial "$rid" || true
    r="$RAW/result.json"
    [[ -s "$RAW/events.jsonl" ]] || die "recover.sh wrote no events"
    local t0i; t0i="$(jq -r 'select(.event=="incident") | .utc' < "$RAW/events.jsonl" | head -1)"
    if [[ -z "$t0i" || "$t0i" == null ]]; then
        # No incident was ever injected (for example the owner declined): the trial never started (review H7).
        fact safety_abort true; fact exclusion_reason_code '"SAFETY_ABORT_BEFORE_T0"'
        check incident_started FAIL
    else ev t0 operator "incident acknowledged" "$t0i"; fi
    if [[ -s "$r" && "$(jq -r .outcome < "$r")" == PASS ]]; then
        local end; end="$(jq -r 'select(.event=="verified") | .utc' < "$RAW/events.jsonl" | tail -1)"
        ev end harness "app healthy, nonce reported and checksum PASS" "$end"
        check checksum PASS; check reconnect PASS
        metric rto_s "$(jq .rto_s < "$r")"; metric rpo_s "$(jq .rpo_s < "$r")"
        metric approval_wait_in_rto_s "$(jq '.approval_wait_in_rto_s // null' < "$r")"
        fact wait_seconds "$(jq '.approval_wait_in_rto_s // 0' < "$r")"
    else check checksum FAIL; check reconnect FAIL; fi
    if bash experiments/recovery/recover.sh cleanup "$rid" > "$RAW/cleanup.log" 2>&1; then deleted "restored instance, trial snapshot and its secret"; ev cleanup_done harness "trial instance and snapshot deleted"; check cleanup PASS; else check cleanup FAIL; fi
}

# --- isolation suite ----------------------------------------------------------------------
suite() {
    local control="${1:?suite N CONTROL.json}" rc=0 crid
    fact experiment_id '"ISOLATION_SUITE"'; fact workload '{"blueprint":"isolation-suite","profile_id":"p5-suite"}'
    # The enforced suite accepts only the control file of <its RUN_ID>-control. The trial id carries its start
    # second, so no control file could match it (pilot 09/12, F1): the suite RUN_ID comes from the control file,
    # which must belong to this window. The trial id stays the run id of the bundle.
    crid="$(jq -r '.run_id // empty' < "$control" 2>/dev/null || true)"
    [[ "$crid" == "$RUN_ID-"*-control ]] || die "control file: run_id must be $RUN_ID-<name>-control (got '${crid:-unreadable}')"
    fact suite_run_id "\"${crid%-control}\""
    ev t0 harness "suite started"
    MODE=eks CTX=zdr-eks NET_PHASE=enforced CONTROL="$control" RUN_ID="${crid%-control}" OUT="$B/acceptance-suite.json" \
        bash tests/isolation/run.sh > "$RAW/suite.log" 2>&1 || rc=$?
    ev end harness "suite finished exit=$rc"
    (( rc == 0 )) && check suite PASS || check suite "FAIL:exit=$rc"
    metric cases "$(jq -c '.summary // null' < "$B/acceptance-suite.json" 2>/dev/null || echo null)"
}

# --- run ----------------------------------------------------------------------------------
# A trial that dies is never dropped (review H6): the exit trap removes a pushed request, writes the facts it has,
# marks the run excluded with a registered code and bundles it. `trial.py analyze` refuses a run without a manifest.
FINISHED=0; ABORT_CODE=""; REQ_FILE=""; REQ_KIND=""; REQ_NAME=""
on_exit() {
    local rc=$?
    (( FINISHED )) && return
    set +e; trap - EXIT
    echo "run_trial: aborted (rc=$rc); writing a partial bundle" >&2
    # In a subshell: a die inside it must not end this handler before the bundle is written.
    [[ -n "$REQ_FILE" ]] && { ( remove_request ) || echo "run_trial: REQUEST STILL ON main: remove $REQ_FILE by hand" >&2; }
    [[ -z "$REQ_FILE" ]] && discard_unpushed
    local had_t0=false; grep -q '"event_type":"t0"' "$B/events.jsonl" 2>/dev/null && had_t0=true
    fact harness_aborted true
    if [[ -n "$ABORT_CODE" ]]; then fact exclusion_reason_code "\"$ABORT_CODE\""
    elif [[ $had_t0 == true ]]; then fact exclusion_reason_code '"EVIDENCE_PIPELINE_FAILURE"'
    else fact safety_abort true; fact exclusion_reason_code '"SAFETY_ABORT_BEFORE_T0"'; fi
    check harness "FAIL:aborted rc=$rc"
    if [[ -e "$B/QUARANTINED.json" ]]; then exit "$rc"; fi
    write_bundle || echo "run_trial: bundle refused for $B: check it by hand" >&2
    exit "$rc"
}
fact_default() { FACTS="$(jq -c --arg k "$1" --argjson v "$2" 'if has($k) then . else .[$k] = $v end' <<< "$FACTS")"; }
write_bundle() {
    # A manual baseline has its counts from the sheet; the runners count their own automated actions.
    [[ $exp == h6 ]] && fact_default manual_interactions 2
    fact_default automated_actions_count "$actions"; fact_default manual_interactions 0; fact_default commands_count 1
    jq . <<< "$FACTS" > "$B/facts.json"
    jq -n --argjson c "$CHECKS" --argjson m "$METRICS" '{checks:$c, metrics:$m}' > "$B/acceptance.json"
    local rc=0
    python -I experiments/lib/trial.py bundle "$(cygpath -m "$B" 2>/dev/null || echo "$B")" \
        --quarantine "$(cygpath -m "$RAW/quarantined-bundle" 2>/dev/null || echo "$RAW/quarantined-bundle")" || rc=$?
    if (( rc == 3 )); then
        # THREAT_MODEL T12: nothing of a leaking bundle stays in the repository, but the run is not dropped:
        # QUARANTINED.json makes `trial.py analyze` refuse until the run is recorded by hand.
        FINISHED=1
        echo "run_trial: identifier or secret in the bundle: files moved to the raw folder, $B/QUARANTINED.json left" >&2
        exit 3
    fi
    return $rc
}
trap on_exit EXIT
# Ctrl-C or a kill also goes through on_exit, so a pushed request is removed and the run is kept.
trap 'exit 130' INT; trap 'exit 143' TERM
declare -A EXP_ID=([h1]=H1_RAG_PROVISIONING [h2]=H2_BATCH_READINESS [h4]=H4_DRIFT_REMEDIATION [h6]=H6_RECOVERY [suite]=ISOLATION_SUITE
                   [h5_pair]="$([[ "$H5_KIND" == reserve ]] && echo H5_RESERVE_OPTIMIZED || echo H2_BATCH_READINESS)"
                   [baseline_manual]="BASELINE_${BL_PATH^^}_MANUAL")
fact experiment_id "\"${EXP_ID[$exp]}\""
fact run_id "\"$rid\""; fact campaign_id "\"$CAMPAIGN\""; fact trial_number "$((10#$n))"
fact official "$([[ "${OFFICIAL:-0}" == 1 ]] && echo true || echo false)"
fact warmup "$([[ "${WARMUP:-0}" == 1 ]] && echo true || echo false)"
fact window_id "\"$RUN_ID\""; fact window_trial_position "$POSITION"
clock_check; source_facts
fact environment "$(jq -cn --arg t "$( [[ $exp =~ ^(h1|h2|h5_pair)$ ]] && echo "$tenant" || echo none)" --arg kv "$(kube_version)" \
    '{account_alias:"zdr-sandbox", region:"us-east-1", az:null, cluster_alias:"zdr-eks", tenant_alias:$t, kubernetes_version:$kv}')"
[[ $exp =~ ^(h1|h2|h5_pair)$ ]] && fact tenant_alias "\"$tenant\""
inventory > "$B/inventory-before.json"
preflight
"$exp" "$@"
inventory > "$B/inventory-after.json"
write_bundle
FINISHED=1
