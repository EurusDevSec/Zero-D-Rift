#!/usr/bin/env python3
"""Decisions of the recovery workflow (SPEC-P8 P8-T3.1, DRF-95). Pure functions on
``aws rds describe-*`` output; recover.sh only calls AWS and kubectl.

  source    the instance may be used as the incident target (name, tag, status)
  restored  the restored instance has the D9 configuration of the source
  result    RTO, RPO and the trial outcome from the event log
No output holds a host, an ARN or an ID.
"""

import argparse
import json
import sys
from datetime import datetime

PREFIX = "zero-drift-recovery-"
SOURCE = PREFIX + "source"
LAB_TAG = {"Key": "zero-drift.io/lab", "Value": "recovery"}


def check_source(db: dict) -> list[str]:
    bad = []
    if db.get("DBInstanceIdentifier") != SOURCE:
        bad.append("name")
    if LAB_TAG not in (db.get("TagList") or []):
        bad.append("tag")
    if db.get("DBInstanceStatus") != "available":
        bad.append("status")
    if not (db.get("Endpoint") or {}).get("Address"):
        bad.append("endpoint")
    return bad


def _shape(db: dict) -> dict:
    return {
        "engine": db.get("Engine"),
        "engine version": db.get("EngineVersion"),
        "class": db.get("DBInstanceClass"),
        "storage type": db.get("StorageType"),
        "storage size": db.get("AllocatedStorage"),
        "subnet group": (db.get("DBSubnetGroup") or {}).get("DBSubnetGroupName"),
        "security groups": sorted(g["VpcSecurityGroupId"] for g in db.get("VpcSecurityGroups") or []),
        "parameter group": sorted(g["DBParameterGroupName"] for g in db.get("DBParameterGroups") or []),
    }


# Fixed by D9, whatever the source says.
D9 = {
    "encryption": ("StorageEncrypted", True),
    "public access": ("PubliclyAccessible", False),
    "multi-az": ("MultiAZ", False),
    "backup retention": ("BackupRetentionPeriod", 0),
    "deletion protection": ("DeletionProtection", False),
}


def check_restored(source: dict, restored: dict, identifier: str) -> list[str]:
    bad = []
    if restored.get("DBInstanceIdentifier") != identifier or not identifier.startswith(PREFIX + "zdr-"):
        bad.append("name")
    if LAB_TAG not in (restored.get("TagList") or []):
        bad.append("tag")
    if restored.get("DBInstanceStatus") != "available":
        bad.append("status")
    want, got = _shape(source), _shape(restored)
    bad += [k for k in want if not want[k] or want[k] != got[k]]
    bad += [k for k, (field, value) in D9.items() if restored.get(field) is not value and restored.get(field) != value]
    host = (restored.get("Endpoint") or {}).get("Address")
    if not host or host == (source.get("Endpoint") or {}).get("Address"):
        bad.append("endpoint")
    return bad


def _t(value: str) -> datetime:
    return datetime.fromisoformat(value.replace("Z", "+00:00"))


def result(events: list[dict]) -> dict:
    """RTO = t0 to the latest of app healthy, nonce reported, checksum PASS.
    RPO = t0 minus the last restored row. A missing event is a FAIL, never a zero."""
    by = {e["event"]: e for e in events}
    out = {"outcome": "FAIL", "rto_s": None, "rpo_s": None, "reason": None, "official": False}
    missing = [n for n in ("incident", "app_healthy", "nonce_reported", "verified") if n not in by]
    if missing:
        return {**out, "reason": "missing: " + " ".join(missing)}
    if by["verified"].get("checksum") != "PASS" or not by["verified"].get("last_restored_ts"):
        return {**out, "reason": "checksum"}
    t0 = _t(by["incident"]["utc"])
    end = max(_t(by[n]["utc"]) for n in ("app_healthy", "nonce_reported", "verified"))
    rto = (end - t0).total_seconds()
    rpo = (t0 - _t(by["verified"]["last_restored_ts"])).total_seconds()
    if rto <= 0 or rpo < 0:
        return {**out, "reason": "clock order"}
    waits = sum(
        (_t(by[f"approved_{n}"]["utc"]) - _t(by[f"asked_{n}"]["utc"])).total_seconds()
        for n in ("switch",)
        if f"approved_{n}" in by and f"asked_{n}" in by
    )
    return {
        **out,
        "outcome": "PASS",
        "rto_s": round(rto, 1),
        "rpo_s": round(rpo, 1),
        "approval_wait_in_rto_s": round(waits, 1),
        "secret_reload_seconds": by["incident"].get("secret_reload_seconds"),
    }


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("cmd", choices=("source", "restored", "result"))

    p.add_argument("--identifier", default="")
    a = p.parse_args()
    if a.cmd == "result":
        out = result([json.loads(line) for line in sys.stdin if line.strip()])
        print(json.dumps(out, sort_keys=True))
        return 0 if out["outcome"] == "PASS" else 1
    data = json.load(sys.stdin)
    if a.cmd == "source":
        bad = check_source(data)
    else:
        bad = check_restored(data[0], data[1], a.identifier)
    print("OK" if not bad else "differs: " + ", ".join(bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
