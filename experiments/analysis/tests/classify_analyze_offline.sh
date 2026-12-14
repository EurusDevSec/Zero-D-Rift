#!/usr/bin/env bash
# Offline test of experiments/analysis/classify_analyze.py on a SYNTHETIC campaign (no AWS, no real bundle).
# Usage: bash experiments/analysis/tests/classify_analyze_offline.sh      -> prints PASS/FAIL lines, exit 0 if all pass
set -uo pipefail
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"; cd "$R" || exit 2
PY="python -I"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
check() { if eval "$2"; then ok "$1"; else no "$1"; fi; }
tree_hash() { (cd "$1" && find . -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-64); }

# Fixture: synthetic campaign, one bundle set INCLUDED (fixture only), one trial folder without manifest.
C="$T/c"; $PY experiments/lib/trial.py synth "$C" >/dev/null || { echo "FAIL  synth"; exit 1; }
S="$(cd "$C" && ls -d zdr-suite-*)"
$PY - "$C/$S/manifest.json" <<'EOF'
import json, sys
p = sys.argv[1]; m = json.load(open(p))
m.update(inclusion_status="INCLUDED", exclusion_reason_code=None)
open(p, "w").write(json.dumps(m, indent=2, sort_keys=True) + "\n")
EOF
O="zdr-h4-20000101T000009Z-002"; mkdir -p "$C/$O/drift"
printf '%s\n' '{"schema_version":"1.0","run_id":"'"$O"'","event_at_utc":"2000-01-01T09:00:00Z","event_type":"t0","source":"harness","status":"synthetic","evidence_ref":"","synthetic":true}' > "$C/$O/events.jsonl"
echo '{"outcome":"MUTATION_NOT_OBSERVED"}' > "$C/$O/drift/result-M3.json"
mkcls() { # $1 out path, $2 suite code, $3 expected manifest status, $4 extra reclassify run_id or "", $5 list orphan (1/0)
  $PY - "$C" "$S" "$O" "$@" <<'EOF'
import hashlib, json, os, sys
c, s, o, out, code, status, extra, orphan = sys.argv[1:9]
h = lambda p: hashlib.sha256(open(p, "rb").read()).hexdigest()
re = [{"run_id": s, "manifest_inclusion_status": status, "inclusion_status": "EXCLUDED",
       "exclusion_reason_code": code, "source": "test"}]
if extra:
    re.append(dict(re[0], run_id=extra))
nm = [{"run_id": o, "experiment_id": "H4_DRIFT_REMEDIATION", "hypothesis_ids": "H4", "trial_number": 2,
       "data_class": "SYNTHETIC", "official": True, "inclusion_status": "EXCLUDED",
       "exclusion_reason_code": "EVIDENCE_PIPELINE_FAILURE", "note": "test", "source": "test",
       "files_sha256": {"events.jsonl": h(os.path.join(c, o, "events.jsonl")),
                        "drift/result-M3.json": h(os.path.join(c, o, "drift", "result-M3.json"))}}]
json.dump({"schema_version": "1.0", "campaign_id": "synthetic", "reclassify": re,
           "no_manifest": nm if orphan == "1" else []}, open(out, "w"))
EOF
}
mkcls "$T/cls.json" EVIDENCE_PIPELINE_FAILURE INCLUDED "" 1
before="$(tree_hash "$C")"
CA="experiments/analysis/classify_analyze.py"

# 1. The frozen analysis refuses the fixture as it is (the folder without manifest), as on the real campaign.
$PY experiments/lib/trial.py analyze "$C" "$T/plain" >/dev/null 2>&1; check "frozen analyze refuses a folder without manifest (exit 4)" '[[ $? -eq 4 ]]'

# 2. Coded run.
$PY "$CA" "$C" "$T/cls.json" "$T/o1" >/dev/null 2>"$T/e1"; rc=$?
check "coded run exits 0" '[[ $rc -eq 0 ]]'
row="$(grep "^[^,]*,[^,]*,$S," "$T/o1/trial_ledger.csv")"
check "coded: suite row EXCLUDED EVIDENCE_PIPELINE_FAILURE" '[[ "$row" == *",EXCLUDED,EVIDENCE_PIPELINE_FAILURE,"* ]]'
check "coded: ledger hash is the bundle manifest's bytes" '[[ "$row" == *"$(sha256sum "$C/$S/manifest.json" | cut -c1-64)" ]]'
check "coded: folder without manifest not in the ledger" '! grep -q "$O" "$T/o1/trial_ledger.csv"'
check "coded: appendix row with t0 from events" 'grep -q "^$O,synthetic,H4_DRIFT_REMEDIATION,H4,2,SYNTHETIC,True,EXCLUDED,EVIDENCE_PIPELINE_FAILURE,2000-01-01T09:00:00Z," "$T/o1/no_manifest_trials.csv"'
for f in classification_applied.json no_manifest_trials.csv; do
  check "coded: dataset_freeze hashes $f" '$PY -c "import json,hashlib,sys;d=json.load(open(sys.argv[1]));assert d[\"outputs\"][sys.argv[2]]==hashlib.sha256(open(sys.argv[3],\"rb\").read()).hexdigest()" "$T/o1/dataset_freeze.json" "$f" "$T/o1/$f"'
done
check "coded: record names mode, classification hash and the reclassified trial" '$PY -c "import json,sys;d=json.load(open(sys.argv[1]));assert d[\"mode\"]==\"coded\" and d[\"classification_sha256\"] and [r[\"run_id\"] for r in d[\"reclassified\"]]==[sys.argv[2]]" "$T/o1/classification_applied.json" "$S"'
check "campaign folder unchanged" '[[ "$(tree_hash "$C")" == "$before" ]]'

# 3. Repeatability: a second coded run gives the same output hashes.
$PY "$CA" "$C" "$T/cls.json" "$T/o2" >/dev/null 2>&1
check "two coded runs: same output hashes" '$PY -c "import json,sys;a,b=(json.load(open(p))[\"outputs\"] for p in sys.argv[1:3]);assert a==b" "$T/o1/dataset_freeze.json" "$T/o2/dataset_freeze.json"'

# 4. Manifest-only run keeps the runner's record.
$PY "$CA" "$C" "$T/cls.json" "$T/o3" --manifest-only >/dev/null 2>&1; rc=$?
check "manifest-only: exit 0 and suite row INCLUDED" '[[ $rc -eq 0 ]] && grep "^[^,]*,[^,]*,$S," "$T/o3/trial_ledger.csv" | grep -q ",INCLUDED,,"'

# 5. Refusals (exit 4, no analysis output).
refuse() { # $1 name, $2 classification, $3 out dir
  local out="$3"; $PY "$CA" "$C" "$2" "$out" >/dev/null 2>"$T/err"; rc=$?
  check "refuses: $1 (no output left)" '[[ $rc -eq 4 && ! -f "$out/trial_ledger.csv" && ! -f "$out/classification_applied.json" ]]'
}
mkdir -p "$T/full"; touch "$T/full/x"; refuse "OUT not empty" "$T/cls.json" "$T/full"
mkcls "$T/c_un.json" EVIDENCE_PIPELINE_FAILURE INCLUDED "" 0;           refuse "a folder without manifest not listed" "$T/c_un.json" "$T/r1"
mkcls "$T/c_x.json" EVIDENCE_PIPELINE_FAILURE INCLUDED "zdr-h1-29990101T000000Z-001" 1; refuse "a listed run that is not in the campaign" "$T/c_x.json" "$T/r2"
mkcls "$T/c_code.json" NOT_A_CODE INCLUDED "" 1;                        refuse "an unregistered code" "$T/c_code.json" "$T/r3"
mkcls "$T/c_st.json" EVIDENCE_PIPELINE_FAILURE EXCLUDED "" 1;           refuse "a manifest status other than the file states" "$T/c_st.json" "$T/r4"
mkcls "$T/c_dup.json" EVIDENCE_PIPELINE_FAILURE INCLUDED "$S" 1;        refuse "a run listed twice" "$T/c_dup.json" "$T/r5"
echo tampered >> "$C/$O/drift/result-M3.json";                           refuse "a folder without manifest whose files changed" "$T/cls.json" "$T/r6"

exit $fail
