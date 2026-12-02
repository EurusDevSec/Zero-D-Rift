"""SYNTHETIC tests for experiments/lib/opencost_idle.py (SPEC-P7 scenario 2).
Run: python -I -m unittest discover -s tests/experiments -v
"""
import datetime as dt
import json
import os
import sys
import tempfile
import unittest
from decimal import Decimal

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "experiments", "lib"))
import opencost_idle as oi  # noqa: E402

T0 = int(dt.datetime(2026, 1, 1, tzinfo=dt.timezone.utc).timestamp())  # SYNTHETIC window start


def utc(t):
    return dt.datetime.fromtimestamp(t, dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def samples(first, last, price, step=30):
    """query_range shape: one sample per step from first to last, both boundaries included."""
    return [[t, price] for t in range(first, last + 1, step)]


def build(d, series, alloc, end):
    os.makedirs(os.path.join(d, "prometheus"))
    os.makedirs(os.path.join(d, "opencost"))
    with open(os.path.join(d, "export_manifest.json"), "w", encoding="utf-8") as f:
        json.dump({"run_id": "SYN", "synthetic": True,
                   "window": {"start_utc": utc(T0), "end_utc": utc(end), "step_s": 30}}, f)
    with open(os.path.join(d, "prometheus", "opencost_node_hourly_cost.jsonl"), "w", encoding="utf-8") as f:
        for s in series:
            f.write(json.dumps({"metric": {"node": "node-x"}, "values": s}) + "\n")
    with open(os.path.join(d, "opencost", "allocation_namespace.json"), "w", encoding="utf-8") as f:
        json.dump(alloc, f)


class IdleTest(unittest.TestCase):
    def test_idle_is_node_cost_minus_allocation(self):
        d = tempfile.mkdtemp()
        # two nodes at 0.12 USD/h for exactly 1 h: 121 samples (both ends), window ends on the last one
        build(d, [samples(T0, T0 + 3600, "0.12")] * 2,
              [{"tenant-a": {"totalCost": 0.05}, "kube-system": {"totalCost": 0.04}}], T0 + 3600)
        out = oi.idle(d)
        self.assertEqual((out["nodes"], out["node_cost_usd"], out["allocated_usd"], out["idle_usd"]),
                         (2, "0.24000", "0.09000", "0.15000"))
        self.assertEqual(out["idle_share"], "0.62500")
        self.assertIsNone(out["opencost_idle_row_usd"])

    def test_samples_are_integrated_to_the_next_sample_not_a_full_step_each(self):
        # Copilot on #122: n samples span n-1 steps. Shape of the P7 export: the window end is
        # 8 s after the last aligned sample; one node leaves in the middle of the window.
        end = T0 + 9518
        stays = samples(T0, T0 + 9510, "0.36")           # 318 samples, held to the end: 9518 s
        leaves = samples(T0 + 600, T0 + 990, "0.36")    # 14 samples, gone after its last: 390 s
        step = Decimal(30)
        self.assertEqual(oi.node_usd(stays, step, Decimal(end)), Decimal("0.36") * 9518 / 3600)
        self.assertEqual(oi.node_usd(leaves, step, Decimal(end)), Decimal("0.36") * 390 / 3600)
        self.assertEqual(len(stays), 318)  # the old rule charged 318 x 30 = 9540 s

    def test_idle_row_of_a_new_export_is_not_counted_as_allocated(self):
        d = tempfile.mkdtemp()
        build(d, [samples(T0, T0 + 3600, "0.12")],
              [{"tenant-a": {"totalCost": 0.05}, "__idle__": {"totalCost": 0.07}}], T0 + 3600)
        out = oi.idle(d)
        self.assertEqual((out["allocated_usd"], out["idle_usd"], out["opencost_idle_row_usd"]),
                         ("0.05000", "0.07000", "0.07000"))

    def test_row_without_total_cost_is_refused_not_zero(self):
        # Codex round 2: {"data":[{"tenant-a":{}}]} gave rc=0 and idle_share 1.00000.
        for rows in ({"tenant-a": {}}, {"tenant-a": {"totalCost": None}}, {"tenant-a": {"totalCost": "0.05"}},
                     {"tenant-a": {"totalCost": True}}, {"tenant-a": {"totalCost": float("nan")}},
                     {"tenant-a": {"totalCost": 0.05}, "__idle__": {}}):
            d = tempfile.mkdtemp()
            build(d, [samples(T0, T0 + 3600, "0.12")], {"data": [rows]}, T0 + 3600)
            self.assertEqual(oi.main([d]), 4, rows)

    def test_explicit_zero_cost_is_accepted(self):
        d = tempfile.mkdtemp()
        build(d, [samples(T0, T0 + 3600, "0.12")], {"data": [{"tenant-a": {"totalCost": 0}}]}, T0 + 3600)
        out = oi.idle(d)
        self.assertEqual((out["allocated_usd"], out["idle_usd"], out["idle_share"]), ("0.00000", "0.12000", "1.00000"))

    def test_committed_p7_export_still_gives_the_audited_idle(self):
        root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
        out = oi.idle(os.path.join(root, "experiments", "runs", "P7-L3-20261202-01", "export"))
        self.assertEqual((out["node_cost_usd"], out["allocated_usd"], out["idle_usd"]), ("0.60360", "0.21896", "0.38464"))

    def test_missing_input_is_refused_not_zero(self):
        d = tempfile.mkdtemp()
        build(d, [], [{}], T0 + 60)
        os.remove(os.path.join(d, "opencost", "allocation_namespace.json"))
        self.assertEqual(oi.main([d]), 4)
        d2 = tempfile.mkdtemp()
        build(d2, [], [{"tenant-a": {"totalCost": 0.05}}], T0 + 60)
        with self.assertRaises(oi.Refused):  # no node series
            oi.idle(d2)


if __name__ == "__main__":
    unittest.main()
