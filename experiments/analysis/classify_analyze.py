#!/usr/bin/env python3
"""Primary analysis of campaign-v1 with the owner-approved classifications (P9-T5, DRF-109; owner decision 14/12).

The frozen `experiments/lib/trial.py` is imported unchanged. This script only:
  1. makes a byte copy of the campaign folder in a temporary place, leaving out the trial folders that have no
     manifest and are listed in the classification file (decision 2A), after checking each one's files by sha256;
  2. in coded mode, wraps `trial.manifests` so the trials listed under "reclassify" carry the addendum's inclusion
     status and exclusion code (decision 1, A+); every listed trial must be found once, with the manifest status the
     file states, and with a code registered in `trial.EXCLUSIONS`;
  3. writes `classification_applied.json` and `no_manifest_trials.csv` into OUT first, so the frozen
     `cmd_analyze` hashes them in `dataset_freeze.json`, then calls `trial.cmd_analyze(copy, OUT)`.
No bundle, manifest or frozen file is written. OUT must not exist or be empty.

Usage:
  python -I experiments/analysis/classify_analyze.py CAMPAIGN_DIR CLASSIFICATION.json OUT [--manifest-only]
--manifest-only skips step 2 (the appendix output: what the runner recorded, minus the folders without manifest).
Exit codes: 0 done, 2 usage, 4 refused (nothing is analysed).
"""
import csv
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
LIB = os.path.abspath(os.path.join(HERE, "..", "lib"))
sys.path.insert(0, LIB)
import trial  # noqa: E402  (frozen; imported, never edited)

SCHEMA = "1.0"
APPENDIX = ["run_id", "campaign_id", "experiment_id", "hypothesis_ids", "trial_number", "data_class", "official",
            "inclusion_status", "exclusion_reason_code", "t0_utc", "note", "source", "files_sha256"]


class Refused(Exception):
    pass


def sha256(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def files_of(d):
    out = {}
    for r, _, fs in os.walk(d):
        for f in fs:
            p = os.path.join(r, f)
            out[os.path.relpath(p, d).replace(os.sep, "/")] = sha256(p)
    return out


def check_no_manifest(campaign, entry):
    d = os.path.join(campaign, entry["run_id"])
    if not os.path.isdir(d):
        raise Refused(f"{entry['run_id']}: listed without manifest, but the folder is missing")
    have = files_of(d)
    if any(p.endswith("manifest.json") for p in have):
        raise Refused(f"{entry['run_id']}: listed without manifest, but it has one; remove it from the file")
    if have != entry["files_sha256"]:
        raise Refused(f"{entry['run_id']}: files or sha256 differ from the classification file")
    t0 = trial.first(trial.events_of(os.path.join(d, "events.jsonl")), "t0")
    return {"run_id": entry["run_id"], "campaign_id": None, "experiment_id": entry["experiment_id"],
            "hypothesis_ids": entry["hypothesis_ids"], "trial_number": entry["trial_number"],
            "data_class": entry["data_class"], "official": entry["official"],
            "inclusion_status": entry["inclusion_status"], "exclusion_reason_code": entry["exclusion_reason_code"],
            "t0_utc": t0, "note": entry.get("note", ""), "source": entry["source"],
            "files_sha256": ";".join(f"{p}={h}" for p, h in sorted(have.items()))}


def stage_copy(campaign, skip, dest):
    """Byte copy of the campaign without the listed top-level folders; every copied file is checked by sha256."""
    shutil.copytree(campaign, dest, ignore=lambda d, names: [n for n in names if os.path.abspath(d) ==
                                                              os.path.abspath(campaign) and n in skip])
    src = {p: h for p, h in files_of(campaign).items() if p.split("/", 1)[0] not in skip}
    if files_of(dest) != src:
        raise Refused("the staging copy differs from the campaign folder")
    return len(src)


def overlay(reclassify, applied):
    """Wrap trial.manifests: the listed trials take the addendum's status and code, nothing else changes."""
    want = {e["run_id"]: e for e in reclassify}
    if len(want) != len(reclassify):
        raise Refused("a run_id is listed twice under reclassify")
    for e in reclassify:
        if e["exclusion_reason_code"] not in trial.EXCLUSIONS:
            raise Refused(f"{e['run_id']}: code {e['exclusion_reason_code']} is not registered (§11.2)")
    original = trial.manifests

    def manifests(root):
        out, seen = [], set()
        for m in original(root):
            e = want.get(m["run_id"])
            if e is not None:
                if m["run_id"] in seen:
                    raise Refused(f"{m['run_id']}: found twice")
                seen.add(m["run_id"])
                if m["inclusion_status"] != e["manifest_inclusion_status"] or m.get("exclusion_reason_code"):
                    raise Refused(f"{m['run_id']}: manifest reads {m['inclusion_status']} "
                                  f"{m.get('exclusion_reason_code')}, the file expects {e['manifest_inclusion_status']}")
                applied.append({"run_id": m["run_id"],
                                "manifest": {"inclusion_status": m["inclusion_status"],
                                             "exclusion_reason_code": m.get("exclusion_reason_code")},
                                "analysis": {"inclusion_status": e["inclusion_status"],
                                             "exclusion_reason_code": e["exclusion_reason_code"]},
                                "source": e["source"]})
                m = dict(m, inclusion_status=e["inclusion_status"], exclusion_reason_code=e["exclusion_reason_code"])
            out.append(m)
        missing = sorted(set(want) - seen)
        if missing:
            raise Refused(f"listed under reclassify but not in the campaign: {missing[0]}")
        return out

    return original, manifests


def run(campaign, cls_path, out, manifest_only=False):
    cls = json.load(open(cls_path, encoding="utf-8"))
    if cls.get("schema_version") != SCHEMA:
        raise Refused(f"classification schema {cls.get('schema_version')} is not {SCHEMA}")
    if os.path.isdir(out) and os.listdir(out):
        raise Refused(f"{out} is not empty")
    nm = cls.get("no_manifest", [])
    rows = [check_no_manifest(campaign, e) for e in nm]
    for r in rows:
        r["campaign_id"] = cls["campaign_id"]
    tmp = tempfile.mkdtemp(prefix="zdr-classify-")
    stage = os.path.join(tmp, "campaign")
    original, made = None, None
    try:
        n = stage_copy(campaign, {e["run_id"] for e in nm}, stage)
        applied = []
        if not manifest_only:
            original, wrapped = overlay(cls.get("reclassify", []), applied)
            wrapped(stage)  # check every entry before any output is written
            applied.clear()
            trial.manifests = wrapped
        made = not os.path.isdir(out)
        os.makedirs(out, exist_ok=True)
        rec = {"schema_version": SCHEMA, "mode": "manifest-only" if manifest_only else "coded",
               "script": "experiments/analysis/classify_analyze.py", "script_sha256": sha256(os.path.abspath(__file__)),
               "analysis": "experiments/lib/trial.py", "analysis_sha256": sha256(os.path.join(LIB, "trial.py")),
               "classification": cls_path.replace(os.sep, "/"), "classification_sha256": sha256(cls_path),
               "staging_files_checked": n, "no_manifest_left_out": [r["run_id"] for r in rows],
               "python": sys.version.split()[0], **git_state()}
        with open(os.path.join(out, "no_manifest_trials.csv"), "w", encoding="utf-8", newline="") as f:
            w = csv.DictWriter(f, fieldnames=APPENDIX, lineterminator="\n")
            w.writeheader()
            for r in rows:
                w.writerow(r)
        listed = sorted(cls.get("reclassify", []), key=lambda e: e["run_id"])
        rec["reclassified"] = [] if manifest_only else [
            {"run_id": e["run_id"], "source": e["source"],
             "manifest": {"inclusion_status": e["manifest_inclusion_status"], "exclusion_reason_code": None},
             "analysis": {"inclusion_status": e["inclusion_status"], "exclusion_reason_code": e["exclusion_reason_code"]}}
            for e in listed]
        # Written before the frozen analysis runs, so dataset_freeze.json hashes it; checked against the run after.
        write_json(os.path.join(out, "classification_applied.json"), rec)
        rc = trial.cmd_analyze(stage, out)
        if not manifest_only and sorted(a["run_id"] for a in applied) != [e["run_id"] for e in listed]:
            raise Refused("the run applied a different set of reclassifications than recorded")
        return rc
    except (Refused, trial.Refused):
        if made is not None:  # leave no half output behind: OUT was empty or new
            for name in os.listdir(out):
                p = os.path.join(out, name)
                shutil.rmtree(p) if os.path.isdir(p) else os.remove(p)
            if made:
                os.rmdir(out)
        raise
    finally:
        if original is not None:
            trial.manifests = original
        shutil.rmtree(tmp, ignore_errors=True)


def git_state():
    """Commit and dirty flag of the checkout this script runs from (EXPERIMENT_PLAN §12.3 item 2)."""
    def git(*a):
        return subprocess.run(["git", "-C", HERE, *a], capture_output=True, text=True, check=True).stdout.strip()
    try:
        return {"commit": git("rev-parse", "HEAD"), "git_dirty": bool(git("status", "--porcelain"))}
    except (OSError, subprocess.CalledProcessError):
        return {"commit": None, "git_dirty": None}


def write_json(path, doc):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(doc, f, indent=2, sort_keys=True)
        f.write("\n")


def main(argv):
    args = [a for a in argv[1:] if a != "--manifest-only"]
    if len(args) != 3:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    try:
        return run(args[0], args[1], args[2], manifest_only="--manifest-only" in argv[1:])
    except (Refused, trial.Refused) as e:
        print(f"classify_analyze: refused: {e}", file=sys.stderr)
        return 4


if __name__ == "__main__":
    sys.exit(main(sys.argv))
