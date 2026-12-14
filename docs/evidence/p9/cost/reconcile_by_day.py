#!/usr/bin/env python3
"""Reconcile computed instance cost with the owner's Cost Explorer reading, one UTC day at a time (P9-T5, DRF-109).

Owner decision 14/12 (question 3): the unit is one UTC day, because Cost Explorer splits by day and not by window.
10/12 holds P9-1 and P9-2; 12/12 holds P9-3 and P9-R. The owner exported Cost Explorer from the console (no API call),
filtered to instance types c6i.large and m5.large, grouped by purchase option, gross (credits not applied).

The per-instance cost is the frozen `experiments/lib/cost_calc.py` `instance_cost`, imported unchanged. Only the
compute part is compared: the Cost Explorer filter by instance type leaves the EBS volume out (it has no instance
type). The volume part is printed so the reader sees its size. Tolerance and status come from `cost_calc.reconcile`
(COST_MEASUREMENT §5): max(5 % of billed, 0.02 USD).

Inputs are read only. Usage:
  python -I docs/evidence/p9/cost/reconcile_by_day.py CAMPAIGN_DIR COSTS_CSV [SUPPORTING_COST_INPUT.json ...]
A supporting file is a cost input collected outside the bundle (P9-3 deviation 3: baseline 5 re-collected); it is
reported in its own column and never replaces a bundle.
"""
import csv
import glob
import json
import os
import sys
from collections import defaultdict
from decimal import Decimal

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.abspath(os.path.join(HERE, "..", "..", "..", "..", "experiments", "lib")))
import cost_calc as cc  # noqa: E402

CAP = {"on-demand": "On Demand($)", "spot": "Spot($)"}


def billed_by_day(path):
    out = {}
    with open(path, encoding="utf-8-sig", newline="") as f:
        for row in csv.DictReader(f):
            day = row["Purchase option"]
            if day[:4].isdigit():
                out[day] = {cap: Decimal(row[col] or "0") for cap, col in CAP.items()}
    return out


def add(agg, seen, doc, source):
    for inst in doc["instances"]:
        key = (inst["instance_type"], inst["launch_utc"], inst.get("zone"))
        if key in seen:
            raise SystemExit(f"refused: one instance in two inputs ({seen[key]}, {source})")
        seen[key] = source
        if inst["launch_utc"][:10] != inst["termination_utc"][:10]:
            raise SystemExit(f"refused: {source} {inst.get('alias')} crosses a UTC day; split it by hand first")
        r = cc.instance_cost(inst, doc["prices"])
        a = agg[(inst["launch_utc"][:10], inst["capacity_type"])]
        a["compute"] += r["_compute"]
        a["volume"] += r["_volume"]
        a["n"] += 1


def main(root, csv_path, supporting):
    new = lambda: {"compute": Decimal(0), "volume": Decimal(0), "n": 0}  # noqa: E731
    bundle, extra, seen = defaultdict(new), defaultdict(new), {}
    for p in sorted(glob.glob(os.path.join(root, "*", "cost", "cost", "cost_input.json"))):
        add(bundle, seen, json.load(open(p, encoding="utf-8")), os.path.basename(os.path.dirname(os.path.dirname(os.path.dirname(p)))))
    for p in supporting:
        add(extra, seen, json.load(open(p, encoding="utf-8")), "supporting:" + os.path.basename(os.path.dirname(os.path.dirname(p))))
    billed = billed_by_day(csv_path)
    sys.stdout.reconfigure(newline="\n")  # LF on every OS, so the output compares byte for byte
    w = csv.writer(sys.stdout, lineterminator="\n")
    w.writerow(["day_utc", "purchase_option", "instances_in_bundles", "computed_compute_bundles_usd",
                "computed_volume_bundles_usd", "status_bundles", "difference_bundles_usd",
                "instances_supporting", "computed_compute_with_supporting_usd", "status_with_supporting",
                "difference_with_supporting_usd", "billed_cost_explorer_usd", "tolerance_usd"])
    days = sorted(set(billed) | {d for d, _ in bundle} | {d for d, _ in extra})
    for day in days:
        for cap in CAP:
            b, e = bundle[(day, cap)], extra[(day, cap)]
            usd = billed.get(day, {}).get(cap)
            if usd is None and not (b["n"] or e["n"]):
                continue
            ref = {"status": "READ", "usd": usd, "read_on": "2026-12-14"} if usd is not None else None
            r1 = cc.reconcile(b["compute"], ref)
            r2 = cc.reconcile(b["compute"] + e["compute"], ref)
            if usd == 0 and not (b["n"] or e["n"]):
                continue
            w.writerow([day, cap, b["n"], cc.r6(b["compute"]), cc.r6(b["volume"]), r1["status"],
                        r1.get("difference_usd", ""), e["n"], r2["computed_usd"], r2["status"],
                        r2.get("difference_usd", ""), r1["billed_usd"], r1.get("tolerance_usd", "")])
    zero = [d for d in sorted(billed) if all(v == 0 for v in billed[d].values())
            and not any(bundle[(d, c)]["n"] or extra[(d, c)]["n"] for c in CAP)]
    print("# days with 0 billed and 0 computed instances: " + (", ".join(zero) or "none"))


if __name__ == "__main__":
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    main(sys.argv[1], sys.argv[2], sys.argv[3:])
