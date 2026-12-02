"""Idle cost from an export made by export_metrics.sh (SPEC-P7 scenario 2).

OpenCost idle = node cost - allocated cost over the same window. Node cost comes from the
exported `opencost_node_hourly_cost` series (price x time until the next sample, see node_usd); allocated cost from
`opencost/allocation_namespace.json` (totalCost of every namespace). Both are OpenCost's own
numbers at public On-Demand prices: an allocation view, not the bill (SPEC-P7 D3).

Used for exports taken before `includeIdle=true` was added to export_metrics.sh.

CLI: python -I opencost_idle.py EXPORT_DIR   -> JSON on stdout; exit 4 when an input is missing
"""
import datetime as dt
import json
import os
import sys
from decimal import Decimal, ROUND_HALF_UP


class Refused(Exception):
    pass


def r5(x):
    return str(Decimal(x).quantize(Decimal("0.00001"), rounding=ROUND_HALF_UP))


def epoch(utc):
    return Decimal(int(dt.datetime.fromisoformat(utc.replace("Z", "+00:00")).timestamp()))


def node_usd(vals, step, end):
    """Integrate one node's hourly price over the time it was observed. Each sample holds until
    the next sample (query_range returns both boundary samples, so n samples span n-1 steps).
    The last sample holds until the window end only when the node was still there at the end
    (end - last < step); a node that left earlier is not extended past its last sample."""
    ts = [Decimal(str(t)) for t, _ in vals]
    usd = Decimal(0)
    for i, (_, price) in enumerate(vals):
        if i + 1 < len(vals):
            dur = min(ts[i + 1], end) - ts[i]
        else:
            dur = end - ts[i] if Decimal(0) <= end - ts[i] < step else Decimal(0)
        usd += Decimal(price) * max(dur, Decimal(0)) / Decimal(3600)
    return usd


def total_cost(name, row):
    """totalCost of one allocation row. A missing, non-numeric or non-finite value is refused, never read
    as 0 (Codex round 2): an absent cost would otherwise become idle. An explicit 0 is a valid cost."""
    v = row.get("totalCost") if isinstance(row, dict) else None
    if isinstance(v, bool) or not isinstance(v, (int, float)):
        raise Refused(f"allocation row {name!r} has no numeric totalCost")
    d = Decimal(str(v))
    if not d.is_finite():
        raise Refused(f"allocation row {name!r} has a non-finite totalCost")
    return d


def idle(export_dir):
    man_p = os.path.join(export_dir, "export_manifest.json")
    series_p = os.path.join(export_dir, "prometheus", "opencost_node_hourly_cost.jsonl")
    alloc_p = os.path.join(export_dir, "opencost", "allocation_namespace.json")
    for p in (man_p, series_p, alloc_p):
        if not os.path.isfile(p):
            raise Refused(f"missing {os.path.relpath(p, export_dir)}")
    with open(man_p, encoding="utf-8") as f:
        man = json.load(f)
    step = Decimal(str(man["window"]["step_s"]))
    end = epoch(man["window"]["end_utc"])
    node, nodes = Decimal(0), 0
    with open(series_p, encoding="utf-8") as f:
        for line in f:
            if not line.strip():
                continue
            vals = json.loads(line)["values"]
            if not vals:
                continue
            nodes += 1
            node += node_usd(vals, step, end)
    with open(alloc_p, encoding="utf-8") as f:
        sets = json.load(f)
    sets = sets.get("data", sets) if isinstance(sets, dict) else sets
    if not sets or not nodes:
        raise Refused("no allocation set or no node cost series")
    rows = sets[0]
    if not isinstance(rows, dict) or not rows:
        raise Refused("first allocation set is empty")
    costs = {k: total_cost(k, r) for k, r in rows.items()}
    allocated = sum((c for k, c in costs.items() if k != "__idle__"), Decimal(0))
    idle_usd = node - allocated
    row = costs.get("__idle__")
    return {"run_id": man.get("run_id"), "synthetic": bool(man.get("synthetic")), "window": man["window"],
            "nodes": nodes, "node_cost_usd": r5(node), "allocated_usd": r5(allocated),
            "idle_usd": r5(idle_usd), "idle_share": r5(idle_usd / node) if node else None,
            # exports with includeIdle=true carry OpenCost's own idle row: kept apart, for comparison
            "opencost_idle_row_usd": r5(row) if row is not None else None,
            "source": "OpenCost node price series and namespace allocation from the export; "
                      "allocation view at public On-Demand prices, not the bill"}


def main(argv=None):
    argv = list(sys.argv[1:] if argv is None else argv)
    if len(argv) != 1:
        print(__doc__.split("CLI:")[1], file=sys.stderr)
        return 2
    try:
        out = idle(argv[0])
    except Refused as e:
        print(f"opencost_idle: REFUSED: {e}", file=sys.stderr)
        return 4
    print(json.dumps(out, indent=1, sort_keys=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
