#!/usr/bin/env python3
"""Run bundle and campaign analysis (SPEC-P8 P8-T4.1, EXPERIMENT_PLAN §8-§13, §15).

  trial.py bundle DIR [--quarantine RAWDIR]
                                 facts.json + events.jsonl + acceptance.json -> manifest.json with every
                                 field of §8, then a leak and secret scan of every file (THREAT_MODEL T12)
                                 and hashes.sha256. Exit 3 on a hit; with --quarantine the files move to
                                 RAWDIR and only QUARANTINED.json (kinds and file names, no values) stays
  trial.py analyze ROOT OUT      every manifest under ROOT -> trial_ledger.csv,
                                 summary_by_experiment.csv, hypothesis_decisions.json,
                                 pairs.csv, recovery.csv, chart_durations.svg, chart_h5_pairs.svg,
                                 chart_recovery.svg, dataset_freeze.json
  trial.py synth OUT             a SYNTHETIC campaign for the L1 dry run of analyze

The runner (experiments/run_trial.sh) writes facts.json and events.jsonl; this file
never calls AWS or Kubernetes. Nothing is hard-coded about a result: every number
in the outputs comes from a manifest, and SYNTHETIC rows never enter a numerator,
a denominator or a percentile (§13).
"""
import csv
import datetime as dt
import hashlib
import json
import math
import os
import re
import secrets
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from export_redact import PATTERNS as ID_PATTERNS, leaks  # noqa: E402

SCHEMA = "1.2"   # 1.2: every §8 field present (null when it does not apply), evidence, cleanup, preflight
CONTRACT = "0.3.0"
STATUSES = {"PASS", "FAILED_TIMEOUT", "FAILED_ACCEPTANCE", "FAILED_CAPACITY", "FAILED_IDENTITY",
            "FAILED_POLICY", "FAILED_CONTROLLER", "FAILED_UNKNOWN", "SAFETY_ABORT", "DRY_RUN_SCHEMA_ONLY"}
EXCLUSIONS = {"SYNTHETIC_NOT_OFFICIAL", "WARMUP_NOT_OFFICIAL", "DUPLICATE_RUN_ID", "WRONG_ARTIFACT_VERSION",
              "CLOCK_SKEW_OUT_OF_BOUND", "EVIDENCE_PIPELINE_FAILURE", "OPERATOR_PROTOCOL_VIOLATION",
              "SAFETY_ABORT_BEFORE_T0"}
# experiment -> (hypotheses, timeout s, latency target s or None, minimum official sample)
EXPERIMENTS = {
    "H1_RAG_PROVISIONING": (["H1", "H3"], 900, 300, 20),
    "H2_BATCH_READINESS": (["H2", "H3"], 1800, 900, 20),
    "H4_DRIFT_REMEDIATION": (["H4"], 600, 120, 20),
    "H6_RECOVERY": (["H6"], 5400, None, 5),
    "ISOLATION_SUITE": ([], 900, None, 1),
    # Manual baselines (§5): RAG ends at the later of readiness and DB query (5,400 s); batch is the H5 baseline arm,
    # ending when its cost window closes; the stop is the sum of the §5.4 limits (3,600 + 2,700 + 1,800 + 1,800 s).
    "BASELINE_RAG_MANUAL": ([], 5400, None, 5),
    "BASELINE_BATCH_MANUAL": (["H5"], 9900, None, 5),
    # Optimized arm of a reserve pair (§15.3): the H2 path, H5 only, never in the H2/H3 sample.
    "H5_RESERVE_OPTIMIZED": (["H5"], 1800, None, 0),
}
BATCH_PATH = ("H2_BATCH_READINESS", "H5_RESERVE_OPTIMIZED")
RUN_ID = re.compile(r"^zdr-[a-z0-9]+-\d{8}T\d{6}Z-\d{3}$")
# THREAT_MODEL T12: secret shapes searched in the raw text of every bundle file (keys included).
# The first one is the synthetic marker: each bundle proves the scanner still sees it before trusting a clean scan.
MARKER = "ZDR-SYNTHETIC-SECRET-"
SECRET_PATTERNS = [
    ("synthetic-marker", re.compile(MARKER + r"[0-9a-f]{16}")),
    ("aws-access-key-id", re.compile(r"\b(?:AKIA|ASIA)[0-9A-Z]{16}\b")),
    ("aws-secret-key", re.compile(r"(?i)aws_secret_access_key[\"']?\s*[=:]\s*[\"']?[A-Za-z0-9/+]{20,}")),
    ("private-key", re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----")),
    ("jwt", re.compile(r"\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}")),
    ("github-token", re.compile(r"\bgh[pousr]_[A-Za-z0-9]{36}\b")),
    ("password-value", re.compile(r"(?i)\b(?:password|passwd|pgpassword)[\"']?\s*[=:]\s*[\"']?[^\s\"',}]{4,}")),
]
HEX_DIGEST = re.compile(r"\b(?:[0-9a-f]{64}|[0-9a-f]{40})\b")
# The EC2 instance metadata address is a fixed public constant, not a resource identifier: the isolation suite
# names it in case T06-metadata (pilot 09/12, F4). Only this exact address is masked; any other IPv4 still quarantines.
IMDS_ADDRESS = re.compile(r"(?<![\d.])169\.254\.169\.254(?![\d.])")
# §8 Cleanup: shared objects a trial may leave (§4.1 allowlist), by experiment.
SHARED = ["eks-cluster", "platform-controllers", "shared-rds", "docs-qa-sandboxes"]
RETAIN = {"H1_RAG_PROVISIONING": SHARED, "H2_BATCH_READINESS": SHARED, "ISOLATION_SUITE": SHARED,
          "H4_DRIFT_REMEDIATION": SHARED + ["drift-lab-declared-group"],
          "H6_RECOVERY": SHARED + ["recovery-source-instance"], "H5_RESERVE_OPTIMIZED": SHARED,
          "BASELINE_RAG_MANUAL": SHARED, "BASELINE_BATCH_MANUAL": SHARED}


class Refused(Exception):
    pass


def ts(s):
    return dt.datetime.fromisoformat(s.replace("Z", "+00:00"))


def load(path, default=None):
    if not os.path.exists(path):
        if default is not None:
            return default
        raise Refused(f"missing {os.path.basename(path)}")
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def events_of(path):
    out = []
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            for line in f:
                if line.strip():
                    out.append(json.loads(line))
    return out


def first(events, etype):
    for e in sorted(events, key=lambda e: e["event_at_utc"]):
        if e["event_type"] == etype:
            return e["event_at_utc"]
    return None


def secs(a, b):
    return None if not (a and b) else round((ts(b) - ts(a)).total_seconds(), 3)


# ---------------------------------------------------------------------------------- bundle

def decide(facts, events, acceptance):
    """result_status, t0, end and duration from the registered events (§6, §15.7)."""
    exp = facts["experiment_id"]
    timeout = EXPERIMENTS[exp][1]
    t0 = first(events, "t0")
    end = first(events, "end")
    checks = acceptance.get("checks", {})
    failed = sorted(k for k, v in checks.items() if v != "PASS")
    if facts.get("data_class") == "SYNTHETIC":
        return "DRY_RUN_SCHEMA_ONLY", t0, end, secs(t0, end)
    if facts.get("safety_abort"):
        return "SAFETY_ABORT", t0, end, secs(t0, end)
    if facts.get("harness_aborted"):
        # The runner died (review H6): kept and excluded by its code, never timed.
        return ("FAILED_UNKNOWN" if t0 else "SAFETY_ABORT"), t0, None, None
    if not t0 and exp in ("H1_RAG_PROVISIONING",) + BATCH_PATH and facts.get("request_pushed_at_utc"):
        return "FAILED_TIMEOUT", None, None, None          # §15.7: never seen by Argo CD
    if not t0:
        raise Refused("no t0 event: the start evidence is missing (EVIDENCE_PIPELINE_FAILURE, §11.2)")
    d = secs(t0, end)
    if d is not None and d < 0:
        raise Refused("end before t0: the time evidence is inconsistent (review M2)")
    if end is None or (d is not None and d > timeout):
        return "FAILED_TIMEOUT", t0, end, d
    if not checks:
        raise Refused("no acceptance check recorded: a PASS needs evidence (review M2)")
    if failed:
        return acceptance.get("error_class") or "FAILED_ACCEPTANCE", t0, end, d
    return "PASS", t0, end, d


def classification(facts):
    if facts.get("data_class") == "SYNTHETIC":
        return "EXCLUDED", "SYNTHETIC_NOT_OFFICIAL"
    if facts.get("warmup") or not facts.get("official"):
        return "EXCLUDED", "WARMUP_NOT_OFFICIAL"
    code = facts.get("exclusion_reason_code")
    if code:
        if code not in EXCLUSIONS:
            raise Refused(f"exclusion code {code} is not registered (§11.2)")
        return "EXCLUDED", code
    return "INCLUDED", None


def manifest(d):
    facts = load(os.path.join(d, "facts.json"))
    events = events_of(os.path.join(d, "events.jsonl"))
    acceptance = load(os.path.join(d, "acceptance.json"), {})
    exp = facts.get("experiment_id")
    if exp not in EXPERIMENTS:
        raise Refused(f"unknown experiment_id {exp}")
    if not RUN_ID.match(facts.get("run_id", "")):
        raise Refused("run_id does not follow zdr-<exp>-<UTC>-<nnn> (§4.1)")
    status, t0, end, dur = decide(facts, events, acceptance)
    incl, code = classification(facts)
    hyp, timeout, _, _ = EXPERIMENTS[exp]
    metrics = acceptance.get("metrics", {})
    env, wl, cost, src = facts.get("environment", {}), facts.get("workload", {}), facts.get("cost", {}), facts.get("source", {})
    # §8: every logical field is present; null means "does not apply or was not read", never a guess.
    m = {
        "schema_version": SCHEMA, "contract_version": CONTRACT,
        "run_id": facts["run_id"], "campaign_id": facts["campaign_id"], "experiment_id": exp,
        "hypothesis_ids": hyp, "trial_number": facts.get("trial_number"),
        "data_class": facts.get("data_class", "OBSERVED"), "official": bool(facts.get("official")),
        "inclusion_status": incl, "exclusion_reason_code": code, "result_status": status,
        "source": {"commit_sha": src.get("commit_sha"), "git_dirty": src.get("git_dirty"),
                   "images": src.get("versions", {}), "charts": src.get("charts", {}),
                   "providers": src.get("providers", {})},
        "environment": {k: env.get(k) for k in ("account_alias", "region", "az", "cluster_alias", "tenant_alias",
                                                 "kubernetes_version")},
        "workload": dict({k: wl.get(k) for k in ("blueprint", "profile_id", "input_size", "input_sha256", "instance_type",
                                                 "capacity_type", "storage", "idle_window_seconds")},
                         timeout_seconds=timeout),
        "preflight": facts.get("preflight"),
        "timestamps": {"preflight_utc": first(events, "preflight"), "t0_utc": t0,
                       "detected_utc": first(events, "detected"), "ready_utc": first(events, "app_ready"),
                       "started_utc": end if exp in BATCH_PATH else first(events, "training_started"),
                       "completed_utc": first(events, "job_complete"), "scale_down_utc": first(events, "scale_down_end"),
                       "recovery_utc": end if exp == "H6_RECOVERY" else None, "end_utc": end,
                       "teardown_complete_utc": first(events, "cleanup_done"),
                       "billing_observed_utc": cost.get("billing_observed_utc")},
        "result": {"duration_seconds": dur, "acceptance_checks": acceptance.get("checks", {}),
                   "error_class": None if status == "PASS" else status,
                   "error_code": acceptance.get("error_code"),
                   "retry_count": facts.get("retry_count", 0),
                   "remediation_count": facts.get("remediation_count", 0),
                   "manual_interactions": facts.get("manual_interactions", 0),
                   "commands_count": facts.get("commands_count", 1),
                   "automated_actions_count": facts.get("automated_actions_count", 0),
                   "wait_seconds": facts.get("wait_seconds", 0),
                   "metrics": metrics},
        "cost": {"variable_compute_usd_gross": cost.get("variable_compute_usd_gross"),
                 "fixed_cost_usd_gross": cost.get("fixed_cost_usd_gross"),
                 "fixed_categories": cost.get("fixed_categories"),
                 "source": cost.get("source"), "billing_status": cost.get("billing_status", "PENDING"),
                 "billing_observed_utc": cost.get("billing_observed_utc")},
        "cleanup": cleanup_of(d, exp, facts),
        "window_id": facts.get("window_id"), "window_trial_position": facts.get("window_trial_position"),
        "tenant_alias": facts.get("tenant_alias"),
    }
    for k in ("t0_source", "request_pushed_at_utc", "argocd_first_seen_read_utc", "argocd_previous_read_utc",
              "argocd_reconciled_at_utc", "argocd_deploy_started_at_utc", "provider_poll_interval_s",
              "secret_reload_seconds", "h5_pair_id", "h5_pair_class", "h5_pair_kind", "cost_attribution",
              "arm_instance_aliases", "capacity_type", "baseline_runbook_run_id", "errors_count"):
        if k in facts:
            m[k] = facts[k]
    return m


def cleanup_of(d, exp, facts):
    """§8 Cleanup: allowlist, what the trial deleted, the inventory after it and the orphan count.
    A READ_FAILED count makes the orphan count null (unknown), never 0."""
    after = load(os.path.join(d, "inventory-after.json"), {})
    keys = ["trial_ragsandboxes", "trial_batchtrainingjobs"]
    if exp in BATCH_PATH:
        keys += ["nodeclaims", "karpenter_instances"]
    if exp == "BASELINE_BATCH_MANUAL":
        keys += ["nodeclaims", "karpenter_instances", "baseline_instances"]
    orphans = None
    if after:
        vals = [after.get(k) for k in keys]
        if all(isinstance(v, int) or (isinstance(v, str) and v.isdigit()) for v in vals):
            orphans = sum(int(v) for v in vals)
    return {"retain_allowlist": RETAIN.get(exp, SHARED), "deleted": facts.get("deleted", []),
            "post_teardown_inventory": "inventory-after.json" if after else None,
            "orphan_count": orphans}


def text_files(d):
    for root, _, files in os.walk(d):
        for n in sorted(files):
            if n != "hashes.sha256":
                yield os.path.join(root, n)


def secret_hits(text):
    return [kind for kind, rx in SECRET_PATTERNS if rx.search(text)]


def scan(d):
    """(file, path, kind, -) for every identifier (export_redact) or secret shape (T12) in the bundle."""
    hits = []
    for p in text_files(d):
        rel = os.path.relpath(p, d).replace("\\", "/")
        with open(p, encoding="utf-8", errors="replace") as f:
            raw = f.read()
        hits += [(rel, "<raw>", kind, None) for kind in secret_hits(raw)]
        # A commit SHA, image digest or file hash can hold 12 digits in a row: not an account ID.
        raw = HEX_DIGEST.sub("<hex-digest>", raw)
        raw = IMDS_ADDRESS.sub("<imds-address>", raw)
        docs = []
        try:
            docs = [json.loads(raw)]
        except ValueError:
            try:
                docs = [json.loads(x) for x in raw.splitlines() if x.strip()]
            except ValueError:
                docs = [raw]
        for doc in docs:
            hits += [(rel,) + h for h in leaks(doc)]
    return hits


def marker_selftest():
    """T12: a fresh synthetic marker must be found, in JSON and in plain text, before a clean scan counts."""
    mark = MARKER + secrets.token_hex(8)
    found = [k for k in secret_hits(json.dumps({"x": mark})) + secret_hits(f"log line {mark} end") if k == "synthetic-marker"]
    if len(found) != 2:
        raise Refused("the secret scanner did not detect the synthetic marker (THREAT_MODEL T12)")
    return "PASS"


def file_hashes(d, skip=()):
    out = {}
    for p in text_files(d):
        rel = os.path.relpath(p, d).replace(os.sep, "/")
        if rel not in skip:
            with open(p, "rb") as f:
                out[rel] = hashlib.sha256(f.read()).hexdigest()
    return out


def quarantine(d, hits, dest):
    """Move every file of a leaking bundle out of the repository; leave kinds and file names only."""
    os.makedirs(dest, exist_ok=False)
    for name in os.listdir(d):
        shutil.move(os.path.join(d, name), os.path.join(dest, name))
    with open(os.path.join(d, "QUARANTINED.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump({"reason": "leak or secret scan hit (THREAT_MODEL T12); files moved to the raw folder",
                   "files": sorted({h[0] for h in hits}), "kinds": sorted({h[2] for h in hits})}, f, indent=2)
        f.write("\n")


def refuse_leak(d, hits, qdir):
    for rel, path, kind, _ in hits[:20]:
        print(f"LEAK  {rel} {path} {kind}", file=sys.stderr)   # never the text itself
    if qdir:
        quarantine(d, hits, qdir)
        print(f"bundle quarantined: only {os.path.join(d, 'QUARANTINED.json')} stays", file=sys.stderr)
    return 3


def cmd_bundle(d, qdir=None):
    m = manifest(d)
    selftest = marker_selftest()
    hits = scan(d)
    if hits:
        return refuse_leak(d, hits, qdir)
    m["evidence"] = {"files_sha256": file_hashes(d),
                     "redaction": {"scanner": "trial.py scan", "identifier_patterns": [k for k, _ in ID_PATTERNS],
                                   "secret_patterns": [k for k, _ in SECRET_PATTERNS],
                                   "marker_selftest": selftest, "hits": 0}}
    with open(os.path.join(d, "manifest.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(m, f, indent=2, sort_keys=True)
        f.write("\n")
    hits = scan(d)                                   # the manifest itself, too
    if hits:
        os.remove(os.path.join(d, "manifest.json"))
        return refuse_leak(d, hits, qdir)
    lines = [f"{h}  {rel}" for rel, h in file_hashes(d).items()]
    with open(os.path.join(d, "hashes.sha256"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    r = m["result"]
    print(json.dumps({"run_id": m["run_id"], "result_status": m["result_status"],
                      "inclusion_status": m["inclusion_status"], "duration_seconds": r["duration_seconds"],
                      "failed_checks": sorted(k for k, v in r["acceptance_checks"].items() if v != "PASS")}))
    return 0


# --------------------------------------------------------------------------------- analyze

def p95(xs):
    """Nearest rank x[ceil(0.95 n)] on sorted values (§10 rule 3)."""
    xs = sorted(xs)
    return xs[math.ceil(0.95 * len(xs)) - 1] if xs else None


def median(xs):
    xs = sorted(xs)
    n = len(xs)
    if not n:
        return None
    return xs[n // 2] if n % 2 else (xs[n // 2 - 1] + xs[n // 2]) / 2


def sd(xs):
    if len(xs) < 2:
        return None
    mu = sum(xs) / len(xs)
    return math.sqrt(sum((x - mu) ** 2 for x in xs) / (len(xs) - 1))


def manifests(root):
    out, seen = [], set()
    for r, dirs, files in os.walk(root):
        if "manifest.json" in files:
            dirs[:] = []
            m = load(os.path.join(r, "manifest.json"))
            if m["run_id"] in seen:
                m = dict(m, inclusion_status="EXCLUDED", exclusion_reason_code="DUPLICATE_RUN_ID")
            seen.add(m["run_id"])
            out.append(m)
    return sorted(out, key=lambda m: (m["experiment_id"], m.get("trial_number") or 0, m["run_id"]))


def official(ms):
    return [m for m in ms if m["data_class"] != "SYNTHETIC" and m["official"] and m["inclusion_status"] == "INCLUDED"]


LEDGER = ["schema_version", "contract_version", "run_id", "campaign_id", "experiment_id", "hypothesis_ids",
          "trial_number", "data_class", "official", "inclusion_status", "exclusion_reason_code", "result_status",
          "blueprint", "profile_id", "commit_sha", "region", "az", "instance_type", "capacity_type", "t0_utc",
          "end_utc", "duration_seconds", "timeout_seconds", "manual_interactions", "commands_count",
          "automated_actions_count", "variable_compute_usd_gross", "fixed_cost_usd_gross", "billing_status",
          "error_class", "evidence_manifest_sha256"]


def ledger_row(m, mdir):
    w, e, r, c = m.get("workload", {}), m.get("environment", {}), m["result"], m.get("cost", {})
    with open(os.path.join(mdir, "manifest.json"), "rb") as f:
        h = hashlib.sha256(f.read()).hexdigest()
    return {"schema_version": m["schema_version"], "contract_version": m["contract_version"], "run_id": m["run_id"],
            "campaign_id": m["campaign_id"], "experiment_id": m["experiment_id"],
            "hypothesis_ids": "|".join(m["hypothesis_ids"]), "trial_number": m.get("trial_number"),
            "data_class": m["data_class"], "official": m["official"], "inclusion_status": m["inclusion_status"],
            "exclusion_reason_code": m.get("exclusion_reason_code") or "", "result_status": m["result_status"],
            "blueprint": w.get("blueprint"), "profile_id": w.get("profile_id"),
            "commit_sha": m.get("source", {}).get("commit_sha"), "region": e.get("region"), "az": e.get("az"),
            "instance_type": w.get("instance_type"), "capacity_type": m.get("capacity_type") or w.get("capacity_type"),
            "t0_utc": m["timestamps"]["t0_utc"], "end_utc": m["timestamps"]["end_utc"],
            "duration_seconds": r["duration_seconds"], "timeout_seconds": w.get("timeout_seconds"),
            "manual_interactions": r["manual_interactions"], "commands_count": r["commands_count"],
            "automated_actions_count": r["automated_actions_count"],
            "variable_compute_usd_gross": c.get("variable_compute_usd_gross"),
            "fixed_cost_usd_gross": c.get("fixed_cost_usd_gross"), "billing_status": c.get("billing_status"),
            "error_class": r.get("error_class") or "", "evidence_manifest_sha256": h}


def decisions(ms, pairs):
    off = official(ms)
    out = {}
    for exp, (hyp, _, target, n_min) in EXPERIMENTS.items():
        rows = [m for m in off if m["experiment_id"] == exp]
        ok = [m["result"]["duration_seconds"] for m in rows if m["result_status"] == "PASS"]
        info = {"attempted": len([m for m in ms if m["experiment_id"] == exp and m["data_class"] != "SYNTHETIC"]),
                "included": len(rows), "success": len(ok), "n_min": n_min,
                "p50": median(ok), "p95": p95(ok), "min": min(ok) if ok else None,
                "max": max(ok) if ok else None, "sd": sd(ok), "target_s": target}
        if exp in ("H1_RAG_PROVISIONING", "H2_BATCH_READINESS"):
            h = hyp[0]
            out[h] = dict(info, decision="INCONCLUSIVE" if len(rows) < n_min else
                          ("PASS" if ok and p95(ok) <= target else "FAIL"),
                          reason=f"included {len(rows)}/{n_min}; p95 of {len(ok)} successful trials")
            out["H3_" + ("RAG" if h == "H1" else "BATCH")] = {
                "success_total": f"{len(ok)}/{len(rows)}",
                "decision": "INCONCLUSIVE" if len(rows) < n_min else ("PASS" if len(ok) >= 18 else "FAIL")}
        elif exp == "H4_DRIFT_REMEDIATION":
            out["H4"] = dict(info, decision="INCONCLUSIVE" if len(rows) < n_min else
                             ("PASS" if len(ok) == len(rows) and p95(ok) <= target else "FAIL"),
                             reason="all included trials need a valid end event; nearest-rank p95")
        elif exp == "H6_RECOVERY":
            out["H6"] = dict(info, success_total=f"{len(ok)}/{len(rows)}",
                             decision="INCONCLUSIVE" if len(rows) < n_min else ("PASS" if len(ok) >= 4 else "FAIL"),
                             rto_s=[m["result"]["metrics"].get("rto_s") for m in rows],
                             rpo_s=[m["result"]["metrics"].get("rpo_s") for m in rows])
    pairs = [p for p in pairs if p["official"]]
    spot = [p for p in pairs if p["h5_pair_class"] == "SPOT"]
    out["H5"] = {"pairs_run": len(pairs), "spot_pairs": len(spot),
                 "fallback": len([p for p in pairs if p["h5_pair_class"] == "ON_DEMAND_FALLBACK"]),
                 "incomplete": len([p for p in pairs if p["h5_pair_class"] == "INCOMPLETE"]),
                 "ratio_spot": ratio(spot),
                 "ratio_all_complete": ratio([p for p in pairs if p["h5_pair_class"] != "INCOMPLETE"])}
    r = out["H5"]["ratio_spot"]
    out["H5"]["decision"] = "INCONCLUSIVE" if len(spot) < 5 or r is None else ("PASS" if r >= 0.40 else "FAIL")
    return out


def ratio(pairs):
    b = sum(p["baseline_usd"] for p in pairs)
    o = sum(p["optimized_usd"] for p in pairs)
    return None if not pairs or b <= 0 else round((b - o) / b, 6)


def pair_rows(ms):
    """H5 pairs from manifests carrying h5_pair_id; a missing or UNATTRIBUTED arm is INCOMPLETE."""
    arms = {}
    for m in ms:
        if m["data_class"] == "SYNTHETIC" or not m.get("h5_pair_id"):
            continue
        arm = "baseline" if m["workload"].get("blueprint") == "manual-baseline" else "optimized"
        a = arms.setdefault(m["h5_pair_id"], {})
        if arm in a:
            raise Refused(f"pair {m['h5_pair_id']} has two {arm} arms: give a make-up arm a new pair id (review H3)")
        a[arm] = m
    rows = []
    for pid, a in sorted(arms.items()):
        b, o = a.get("baseline"), a.get("optimized")
        usd = lambda m: (m or {}).get("cost", {}).get("variable_compute_usd_gross")  # noqa: E731
        # §6 H5 cost arm: the workload completes within 2,700 s; the H2 path allows 4,500 s, so check it here.
        # A bundle written before the metric existed (pilot 09/12) falls back to t0 -> Job complete.
        wl = lambda m: (m or {}).get("result", {}).get("metrics", {}).get("h5_workload_s", secs(  # noqa: E731
            (m or {}).get("timestamps", {}).get("t0_utc"), (m or {}).get("timestamps", {}).get("completed_utc")))
        complete = all(x and x["result_status"] == "PASS" and x.get("cost_attribution") == "MATCHED"
                       and usd(x) is not None and wl(x) is not None and wl(x) <= 2700 for x in (b, o))
        cls = "INCOMPLETE" if not complete else ("SPOT" if o.get("capacity_type") == "spot" else "ON_DEMAND_FALLBACK")
        # A pair counts for H5 only when both arms are official and included (review H3: warm-up pairs counted).
        off = all(x and x.get("official") and x.get("inclusion_status") == "INCLUDED" for x in (b, o))
        rows.append({"h5_pair_id": pid, "official": off, "h5_pair_class": cls, "h5_pair_kind": (o or b or {}).get("h5_pair_kind"),
                     "baseline_usd": float(usd(b)) if complete else None,
                     "optimized_usd": float(usd(o)) if complete else None,
                     "pair_ratio": None if not complete else round((float(usd(b)) - float(usd(o))) / float(usd(b)), 6)})
    return rows


# ----------------------------------------------------------------------------------- charts
# Static SVG for the report (P8-T4.1 "charts"). Deterministic: same manifests -> same bytes, so the chart hashes
# in dataset_freeze.json mean something. No dependency beyond the standard library. One y-axis per panel; colors are
# the first two slots of a validated categorical palette (CVD and normal-vision separation PASS); every mark has a
# <title> tooltip and a value label, and the CSV next to each chart is its table view.
INK, INK2, GRID, BLUE, ORANGE = "#191919", "#666666", "#e5e5e5", "#257de0", "#f47230"


def esc(s):
    return str(s).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace('"', "&quot;")


def nice_max(v):
    if not v or v <= 0:
        return 1.0
    e = 10 ** math.floor(math.log10(v))
    for m in (1, 2, 2.5, 5, 10):
        if v <= m * e:
            return m * e
    return 10 * e


def fmt(v):
    return f"{v:.4f}".rstrip("0").rstrip(".") if isinstance(v, float) and v < 1 else f"{v:g}"


def svg(w, h, body, title):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" '
            f'font-family="Segoe UI, Helvetica, Arial, sans-serif" role="img" aria-label="{esc(title)}">\n'
            f'<rect width="{w}" height="{h}" fill="#ffffff"/>\n{body}</svg>\n')


def panel(x, y, w, h, title, unit, ymax, marks, refs=()):
    """One panel: title, recessive grid with 4 steps, y labels, marks (already SVG) and dashed reference lines."""
    top = nice_max(ymax)
    out = [f'<text x="{x}" y="{y - 10}" font-size="13" font-weight="600" fill="{INK}">{esc(title)}</text>']
    for i in range(5):
        v = top * i / 4
        gy = y + h - h * i / 4
        out.append(f'<line x1="{x}" x2="{x + w}" y1="{gy:.1f}" y2="{gy:.1f}" stroke="{GRID}" stroke-width="1"/>')
        out.append(f'<text x="{x - 6}" y="{gy + 4:.1f}" font-size="11" fill="{INK2}" text-anchor="end">{fmt(v)}</text>')
    out.append(f'<text x="{x - 6}" y="{y - 10}" font-size="11" fill="{INK2}" text-anchor="end">{esc(unit)}</text>')
    for label, v in refs:
        if v is not None and v <= top:
            ry = y + h - h * v / top
            out.append(f'<line x1="{x}" x2="{x + w}" y1="{ry:.1f}" y2="{ry:.1f}" stroke="{INK2}" stroke-width="1" '
                       f'stroke-dasharray="4 3"/>')
            out.append(f'<text x="{x + w}" y="{ry - 4:.1f}" font-size="11" fill="{INK2}" text-anchor="end">'
                       f'{esc(label)} {fmt(v)}</text>')
    return "\n".join(out + [m(x, y, w, h, top) for m in marks]) + "\n"


def dots(points):
    """points: (label, value, counted) in trial order. Filled = official and included; hollow = not counted."""
    def draw(x, y, w, h, top):
        out, n = [], max(len(points), 1)
        for i, (label, v, counted) in enumerate(points):
            cx = x + w * (i + 0.5) / n
            cy = y + h - h * v / top
            fill = BLUE if counted else "#ffffff"
            out.append(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="5" fill="{fill}" stroke="{BLUE}" stroke-width="2">'
                       f'<title>{esc(label)}: {fmt(v)}{"" if counted else " (not counted)"}</title></circle>')
        return "\n".join(out)
    return draw


def bar(x0, w, y, h, v, top, color, tip):
    """A bar anchored to the baseline with a 4 px rounded data end and its value above it."""
    bh = max(h * v / top, 1.0)
    yt, yb, r = y + h - bh, y + h, min(4.0, bh, w / 2)
    d = (f"M{x0:.1f},{yb:.1f} V{yt + r:.1f} Q{x0:.1f},{yt:.1f} {x0 + r:.1f},{yt:.1f} H{x0 + w - r:.1f} "
         f"Q{x0 + w:.1f},{yt:.1f} {x0 + w:.1f},{yt + r:.1f} V{yb:.1f} Z")
    return (f'<path d="{d}" fill="{color}"><title>{esc(tip)}</title></path>\n'
            f'<text x="{x0 + w / 2:.1f}" y="{yt - 4:.1f}" font-size="10" fill="{INK}" text-anchor="middle">{fmt(v)}</text>')


def write_charts(out, ms, pairs):
    """chart_durations.svg (H1, H2, H4), chart_h5_pairs.svg, chart_recovery.svg (RTO and RPO, two panels)."""
    real = [m for m in ms if m["data_class"] != "SYNTHETIC"]
    counted = {m["run_id"] for m in official(ms)}

    def series(exp, key=None):
        pts = []
        for m in real:
            if m["experiment_id"] != exp:
                continue
            v = m["result"]["metrics"].get(key) if key else (
                m["result"]["duration_seconds"] if m["result_status"] == "PASS" else None)
            if isinstance(v, (int, float)):
                pts.append((f'{m["run_id"]} {m["result_status"]}', float(v), m["run_id"] in counted))
        return pts

    body, y = [], 40
    for exp, name in (("H1_RAG_PROVISIONING", "H1 RAGSandbox provisioning"), ("H2_BATCH_READINESS", "H2 batch readiness"),
                      ("H4_DRIFT_REMEDIATION", "H4 drift remediation")):
        pts = series(exp)
        ok = [v for _, v, c in pts if c]
        target = EXPERIMENTS[exp][2]
        body.append(panel(60, y, 560, 140, f"{name}: {len(pts)} successful trial{'' if len(pts) == 1 else 's'}", "s",
                          max([v for _, v, _ in pts] + [target]), [dots(pts)],
                          refs=[("target", target), ("p95", p95(ok))]))
        y += 200
    body.append(f'<text x="60" y="{y - 24}" font-size="11" fill="{INK2}">Filled: official and included. '
                f'Hollow: warm-up, pilot or excluded (not counted).</text>\n'
                f'<text x="60" y="{y - 8}" font-size="11" fill="{INK2}">Failed trials have no duration; '
                f'they are in trial_ledger.csv.</text>\n')
    with open(os.path.join(out, "chart_durations.svg"), "w", encoding="utf-8", newline="\n") as f:
        f.write(svg(680, y, "".join(body), "Trial durations against target"))

    done = [p for p in pairs if p["h5_pair_class"] != "INCOMPLETE"]
    top = nice_max(max([p["baseline_usd"] for p in done] + [p["optimized_usd"] for p in done] + [0.0001]))
    marks = []
    slot = 560 / max(len(done), 1)
    for i, p in enumerate(done):
        x0 = 60 + slot * i + slot * 0.2
        bw = min(slot * 0.28, 40)
        marks.append(bar(x0, bw, 60, 180, p["baseline_usd"], top, BLUE, f'{p["h5_pair_id"]} baseline USD'))
        marks.append(bar(x0 + bw + 2, bw, 60, 180, p["optimized_usd"], top, ORANGE,
                         f'{p["h5_pair_id"]} optimized USD ({p["h5_pair_class"]})'))
        marks.append(f'<text x="{x0 + bw + 1:.1f}" y="256" font-size="11" fill="{INK}" text-anchor="middle">'
                     f'{esc(p["h5_pair_id"])}{"" if p["official"] else " (not counted)"}</text>')
    legend = (f'<rect x="60" y="272" width="10" height="10" rx="2" fill="{BLUE}"/>'
              f'<text x="76" y="281" font-size="11" fill="{INK}">baseline (manual, On-Demand)</text>'
              f'<rect x="260" y="272" width="10" height="10" rx="2" fill="{ORANGE}"/>'
              f'<text x="276" y="281" font-size="11" fill="{INK}">optimized (KEDA + Karpenter)</text>\n')
    note = (f'<text x="60" y="300" font-size="11" fill="{INK2}">{len(done)} complete pairs of {len(pairs)}; '
            f'incomplete pairs have no cost bars (pairs.csv).</text>\n')
    body = panel(60, 60, 560, 180, "H5 variable compute per pair", "USD", top, [lambda *a: "\n".join(marks)])
    with open(os.path.join(out, "chart_h5_pairs.svg"), "w", encoding="utf-8", newline="\n") as f:
        f.write(svg(680, 320, body + legend + note, "H5 variable compute per pair"))

    rto, rpo = series("H6_RECOVERY", "rto_s"), series("H6_RECOVERY", "rpo_s")
    body = (panel(60, 40, 560, 140, f"H6 RTO: {len(rto)} trial{'' if len(rto) == 1 else 's'}", "s", max([v for _, v, _ in rto] + [1]), [dots(rto)])
            + panel(60, 240, 560, 140, f"H6 RPO: {len(rpo)} trial{'' if len(rpo) == 1 else 's'}", "s", max([v for _, v, _ in rpo] + [1]), [dots(rpo)])
            + f'<text x="60" y="410" font-size="11" fill="{INK2}">Filled: official and included. Hollow: not counted. '
              f'Table: recovery.csv.</text>\n')
    with open(os.path.join(out, "chart_recovery.svg"), "w", encoding="utf-8", newline="\n") as f:
        f.write(svg(680, 430, body, "H6 recovery time and data loss"))


def write_csv(path, rows, header):
    with open(path, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=header, lineterminator="\n")
        w.writeheader()
        for r in rows:
            w.writerow(r)


def cmd_analyze(root, out):
    os.makedirs(out, exist_ok=True)
    found, orphans = [], []
    for r, dirs, files in os.walk(root):
        if "manifest.json" in files:
            found.append(r)
            # Folders inside a bundle (the cost timeline of an H5 arm has its own events.jsonl) are part of it,
            # not trials of their own (pilot 09/12: the H5 arm made the analysis refuse the campaign).
            dirs[:] = []
        elif "events.jsonl" in files or "facts.json" in files or "QUARANTINED.json" in files:
            orphans.append(os.path.relpath(r, root))
    if orphans:
        # A trial directory without a manifest would vanish from the denominators (review H6).
        raise Refused(f"{len(orphans)} trial directories have no manifest (first: {orphans[0]}); bundle or record them first")
    ms = manifests(root)
    by_id = {}
    for r in found:
        by_id.setdefault(load(os.path.join(r, "manifest.json"))["run_id"], r)
    write_csv(os.path.join(out, "trial_ledger.csv"), [ledger_row(m, by_id[m["run_id"]]) for m in ms], LEDGER)
    pairs = pair_rows(ms)
    write_csv(os.path.join(out, "pairs.csv"), pairs,
              ["h5_pair_id", "official", "h5_pair_class", "h5_pair_kind", "baseline_usd", "optimized_usd", "pair_ratio"])
    rec = [m for m in official(ms) if m["experiment_id"] == "H6_RECOVERY"]
    write_csv(os.path.join(out, "recovery.csv"),
              [{"run_id": m["run_id"], "result_status": m["result_status"],
                "rto_s": m["result"]["metrics"].get("rto_s"), "rpo_s": m["result"]["metrics"].get("rpo_s"),
                "checksum": m["result"]["acceptance_checks"].get("checksum")} for m in rec],
              ["run_id", "result_status", "rto_s", "rpo_s", "checksum"])
    dec = decisions(ms, pairs)
    summary = []
    for exp in EXPERIMENTS:
        rows = [m for m in ms if m["experiment_id"] == exp and m["data_class"] != "SYNTHETIC"]
        inc = [m for m in rows if m["inclusion_status"] == "INCLUDED" and m["official"]]
        ok = [m["result"]["duration_seconds"] for m in inc if m["result_status"] == "PASS"]
        summary.append({"experiment_id": exp, "attempted": len(rows), "included": len(inc),
                        "excluded": len(rows) - len(inc), "success_total": f"{len(ok)}/{len(inc)}",
                        "min": min(ok) if ok else None, "max": max(ok) if ok else None, "p50": median(ok),
                        "p95": p95(ok), "sd": sd(ok)})
    write_csv(os.path.join(out, "summary_by_experiment.csv"), summary,
              ["experiment_id", "attempted", "included", "excluded", "success_total", "min", "max", "p50", "p95", "sd"])
    with open(os.path.join(out, "hypothesis_decisions.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(dec, f, indent=2, sort_keys=True)
        f.write("\n")
    write_charts(out, ms, pairs)
    files =sorted(p for p in os.listdir(out) if p != "dataset_freeze.json")
    freeze = {"schema_version": SCHEMA, "analysis": "experiments/lib/trial.py",
              "created_utc": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
              "inputs": {m["run_id"]: ledger_row(m, by_id[m["run_id"]])["evidence_manifest_sha256"] for m in ms},
              "outputs": {p: hashlib.sha256(open(os.path.join(out, p), "rb").read()).hexdigest() for p in files}}
    with open(os.path.join(out, "dataset_freeze.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(freeze, f, indent=2, sort_keys=True)
        f.write("\n")
    print(json.dumps({k: v.get("decision") for k, v in dec.items()}, sort_keys=True))
    return 0


# ----------------------------------------------------------------------------------- synth

def cmd_synth(out):
    """A SYNTHETIC campaign: one bundle per experiment plus one H5 pair, all excluded by design."""
    base = dt.datetime(2000, 1, 1, tzinfo=dt.timezone.utc)
    specs = [("h1", "H1_RAG_PROVISIONING", 120), ("h2", "H2_BATCH_READINESS", 400), ("h4", "H4_DRIFT_REMEDIATION", 70),
             ("h6", "H6_RECOVERY", 1500), ("suite", "ISOLATION_SUITE", 300)]
    for i, (short, exp, dur) in enumerate(specs, 1):
        rid = f"zdr-{short}-20000101T0000{i:02d}Z-001"
        d = os.path.join(out, rid)
        os.makedirs(d, exist_ok=True)
        t0 = base + dt.timedelta(hours=i)
        z = lambda t: t.strftime("%Y-%m-%dT%H:%M:%SZ")  # noqa: E731
        with open(os.path.join(d, "facts.json"), "w", encoding="utf-8") as f:
            json.dump({"run_id": rid, "campaign_id": "synthetic", "experiment_id": exp, "trial_number": 1,
                       "data_class": "SYNTHETIC", "official": True, "h5_pair_id": "S1" if short == "h2" else None,
                       "cost_attribution": "MATCHED", "capacity_type": "spot",
                       "cost": {"variable_compute_usd_gross": "0.01", "billing_status": "SYNTHETIC_NOT_QUERIED"},
                       "workload": {"blueprint": "BatchTrainingJob" if short == "h2" else exp}}, f)
        with open(os.path.join(d, "events.jsonl"), "w", encoding="utf-8") as f:
            for et, t in (("t0", t0), ("end", t0 + dt.timedelta(seconds=dur))):
                f.write(json.dumps({"schema_version": "1.0", "run_id": rid, "event_at_utc": z(t), "event_type": et,
                                    "source": "operator", "status": "synthetic", "evidence_ref": "", "synthetic": True}) + "\n")
        with open(os.path.join(d, "acceptance.json"), "w", encoding="utf-8") as f:
            json.dump({"checks": {"synthetic": "PASS"}, "metrics": {"rto_s": dur, "rpo_s": 40}}, f)
        rc = cmd_bundle(d)
        if rc:
            return rc
    return 0


def main(argv):
    try:
        if len(argv) == 3 and argv[1] == "bundle":
            return cmd_bundle(argv[2])
        if len(argv) == 5 and argv[1] == "bundle" and argv[3] == "--quarantine":
            return cmd_bundle(argv[2], argv[4])
        if len(argv) == 4 and argv[1] == "analyze":
            return cmd_analyze(argv[2], argv[3])
        if len(argv) == 3 and argv[1] == "synth":
            return cmd_synth(argv[2])
    except Refused as e:
        print(f"trial: refused: {e}", file=sys.stderr)
        return 4
    print(__doc__.strip(), file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
