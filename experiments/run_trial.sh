#!/usr/bin/env bash
# One trial of the campaign (SPEC-P8 P8-T4.1, EXPERIMENT_PLAN §4, §6, §8, §15).
#
#   AWS_PROFILE=zdr-tf AWS_REGION=us-east-1 RUN_ID=<window run id> EXPIRES_AT=... \
#   CAMPAIGN=<id> POSITION=<n in window> [OFFICIAL=1] [WARMUP=1] experiments/run_trial.sh <exp> <trial> [args]
#     h1 N            RAGSandbox  tenant by N (odd tenant-a, even tenant-b, §15.6)
#     h2 N [PAIR]     BatchTrainingJob, same tenants; PAIR = H5 pair id (records the cost arm)
#     h4 N MUT        drift: observe.sh + mutate.sh of the registered mutation (M2 or M3)
#     h6 N            recovery: recover.sh trial (asks the owner twice; run it in the owner's terminal)
#     suite N CONTROL isolation suite, enforced phase, with the control file of the same run
#
# Writes experiments/runs/<CAMPAIGN>/<run_id>/: facts.json, events.jsonl,
# acceptance.json, inventory-before.json, inventory-after.json, then
# `trial.py bundle` adds manifest.json and hashes.sha256 (and refuses on a leak).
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
[[ "$exp" =~ ^(h1|h2|h4|h6|suite)$ && "$n" =~ ^[0-9]{1,3}$ ]] || { sed -n 2,13p "$0"; exit 2; }
: "${AWS_PROFILE:?}" "${AWS_REGION:?}" "${RUN_ID:?window run id}" "${EXPIRES_AT:?}" "${CAMPAIGN:?campaign id}" "${POSITION:?position in window}"
[[ "$CAMPAIGN" =~ ^[a-z0-9-]{3,40}$ ]] || die "CAMPAIGN: lowercase, digits, hyphens"
K=(kubectl --context zdr-eks)
now() { date -u +%Y-%m-%dT%H:%M:%S.%3NZ; }
since() { echo $(( $(date -u +%s) - $(date -u -d "$1" +%s) )); }
seq3="$(printf %03d "$((10#$n))")"
rid="zdr-$exp-$(date -u +%Y%m%dT%H%M%SZ)-$seq3"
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
    local c
    # A successful read prints its line count (0 for an empty list); a failed read prints "READ_FAILED" (review B1).
    c() { local o; if o="$("$@" 2>/dev/null)"; then grep -c . <<< "$o" || true; else echo '"READ_FAILED"'; fi; }
    jq -cn --argjson rag "$(c "${K[@]}" get ragsandbox -A -o name)" --argjson btj "$(c "${K[@]}" get batchtrainingjob -A -o name)" \
        --argjson nc "$(c "${K[@]}" get nodeclaims -o name)" \
        --arg ki "$(timeout 60 aws ec2 describe-instances --filters Name=tag-key,Values=karpenter.sh/nodepool \
            Name=instance-state-name,Values=pending,running,stopping,stopped,shutting-down \
            --query 'length(Reservations[].Instances[])' --output text </dev/null 2>/dev/null | tr -d '\r' || echo READ_FAILED)" \
        --arg at "$(now)" '{at:$at, ragsandboxes:$rag, batchtrainingjobs:$btj, nodeclaims:$nc, karpenter_instances:$ki}'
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
        '{commit_sha:$c, git_dirty:$d, versions:{"rag-sandbox":$rag, "batch-training":$bt}}')"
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
    (cd "$WT" && bash gitops/check.sh >/dev/null 2>&1) || die "gitops/check.sh fails on the request change"
    # Explicit checks: set -e does not reach inside the $(push_request ...) subshell (review M6).
    git -C "$WT" add -A gitops/requests || die "git add failed"
    git -C "$WT" commit -q -m "$1" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" || die "git commit failed"
    git -C "$WT" push -q origin HEAD:main || die "push to main failed"
    git -C "$WT" rev-parse HEAD
}
worktree() {
    if [[ ! -d "$WT" ]]; then git worktree add -q --detach "$WT" origin/main; fi
    git -C "$WT" fetch -q origin main && git -C "$WT" checkout -q --detach origin/main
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
            if [[ "$st" == ACTIVE && "${av:-0}" -ge 1 ]]; then ready="$(now)"; ev app_ready kubernetes "ACTIVE, available=$av" "$ready"; fi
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
    if bash infra/p4-window/window.sh cleanup "$tenant" "$name" > "$RAW/cleanup.log" 2>&1; then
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
    fact experiment_id '"H2_BATCH_READINESS"'
    [[ -n "$pair" ]] && { fact h5_pair_id "\"$pair\""; fact h5_pair_kind '"planned"'; }
    local st; st="$(MODE=eks CTX=zdr-eks OUT=/dev/null bash gitops/tests/batch-suite.sh stats 2>/dev/null || echo READ_FAILED)"
    [[ "$st" == "visible=0 inflight=0"* ]] || die "queue not empty ($st): purge first (D3)"
    [[ "$(inventory | jq -r '"\(.batchtrainingjobs) \(.nodeclaims)"')" == "0 0" ]] || die "a batch request or node exists (batch_optimized violated)"
    worktree
    printf 'apiVersion: kro.run/v1alpha1\nkind: BatchTrainingJob\nmetadata:\n  name: %s\n  namespace: %s\nspec:\n  steps: 300\n  runAttempt: 1\n  failProfile: normal\n' "$name" "$tenant" > "$WT/$f"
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
                local nl; nl="$("${K[@]}" get node "$node" -o jsonpath='{.metadata.labels.karpenter\.sh/capacity-type} {.metadata.labels.node\.kubernetes\.io/instance-type}' 2>/dev/null)" || nl="READ_FAILED READ_FAILED"
                read -r cap itype <<< "$nl" || true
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
    fact capacity_type "\"${cap:-unknown}\""
    fact workload "$(jq -cn --arg c "${cap:-unknown}" --arg t "${itype:-unknown}" '{blueprint:"BatchTrainingJob", profile_id:"batch-cpu-small-v1", instance_type:$t, capacity_type:$c, idle_window_seconds:0}')"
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
    if bash infra/p6-window/window.sh cleanup "$tenant" "$name" > "$RAW/cleanup.log" 2>&1; then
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
    metric detection_s "$(jq -c '.detection_s // null' < "$res")"
    metric first_poll_after_t0_s "$(jq -c '.first_poll_after_t0_s // null' < "$res")"
    metric poll_gap_max_s "$(jq -c '.poll_gap_max_s // null' < "$res")"
    bash infra/p8-window/drift-lab.sh status > "$RAW/status-after.txt" 2>&1 || true
    # Read each condition by name: the order of Ready and Synced is not fixed (07/12 finding 2).
    local lab; lab="$(grep '^drift-lab-declared: ' "$RAW/status-after.txt" | tr -d '\r')"
    if [[ " ${lab#*: } " == *" Ready=True "* && " ${lab#*: } " == *" Synced=True "* ]]; then
        ev cleanup_done harness "lab Ready and Synced"; check drift_clean_after PASS
    else check drift_clean_after FAIL; fi
}

# --- H6 ---------------------------------------------------------------------------------
h6() {
    local r
    fact experiment_id '"H6_RECOVERY"'; fact secret_reload_seconds 5
    fact workload '{"blueprint":"recovery-lab","profile_id":"rds-snapshot-restore-v1","instance_type":"db.t4g.micro"}'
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
    else check checksum FAIL; check reconnect FAIL; fi
    if bash experiments/recovery/recover.sh cleanup "$rid" > "$RAW/cleanup.log" 2>&1; then ev cleanup_done harness "trial instance and snapshot deleted"; check cleanup PASS; else check cleanup FAIL; fi
}

# --- isolation suite ----------------------------------------------------------------------
suite() {
    local control="${1:?suite N CONTROL.json}" rc=0
    fact experiment_id '"ISOLATION_SUITE"'; fact workload '{"blueprint":"isolation-suite","profile_id":"p5-suite"}'
    ev t0 harness "suite started"
    MODE=eks CTX=zdr-eks NET_PHASE=enforced CONTROL="$control" RUN_ID="$rid" OUT="$B/acceptance-suite.json" \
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
    local had_t0=false; grep -q '"event_type":"t0"' "$B/events.jsonl" 2>/dev/null && had_t0=true
    fact harness_aborted true
    if [[ -n "$ABORT_CODE" ]]; then fact exclusion_reason_code "\"$ABORT_CODE\""
    elif [[ $had_t0 == true ]]; then fact exclusion_reason_code '"EVIDENCE_PIPELINE_FAILURE"'
    else fact safety_abort true; fact exclusion_reason_code '"SAFETY_ABORT_BEFORE_T0"'; fi
    check harness "FAIL:aborted rc=$rc"
    write_bundle || echo "run_trial: bundle refused for $B: check it by hand" >&2
    exit "$rc"
}
write_bundle() {
    fact automated_actions_count "$actions"; fact manual_interactions 0; fact commands_count 1
    [[ $exp == h6 ]] && fact manual_interactions 2
    jq . <<< "$FACTS" > "$B/facts.json"
    jq -n --argjson c "$CHECKS" --argjson m "$METRICS" '{checks:$c, metrics:$m}' > "$B/acceptance.json"
    python -I experiments/lib/trial.py bundle "$(cygpath -m "$B" 2>/dev/null || echo "$B")"
}
trap on_exit EXIT
# Ctrl-C or a kill also goes through on_exit, so a pushed request is removed and the run is kept.
trap 'exit 130' INT; trap 'exit 143' TERM
declare -A EXP_ID=([h1]=H1_RAG_PROVISIONING [h2]=H2_BATCH_READINESS [h4]=H4_DRIFT_REMEDIATION [h6]=H6_RECOVERY [suite]=ISOLATION_SUITE)
fact experiment_id "\"${EXP_ID[$exp]}\""
fact run_id "\"$rid\""; fact campaign_id "\"$CAMPAIGN\""; fact trial_number "$((10#$n))"
fact official "$([[ "${OFFICIAL:-0}" == 1 ]] && echo true || echo false)"
fact warmup "$([[ "${WARMUP:-0}" == 1 ]] && echo true || echo false)"
fact window_id "\"$RUN_ID\""; fact window_trial_position "$POSITION"
clock_check; source_facts
fact environment "$(jq -cn --arg t "$( [[ $exp == h1 || $exp == h2 ]] && echo "$tenant" || echo none)" '{account_alias:"zdr-sandbox", region:"us-east-1", cluster_alias:"zdr-eks", tenant_alias:$t}')"
[[ $exp == h1 || $exp == h2 ]] && fact tenant_alias "\"$tenant\""
inventory > "$B/inventory-before.json"
ev preflight harness "clock and state checked"
"$exp" "$@"
inventory > "$B/inventory-after.json"
write_bundle
FINISHED=1
