"""SYNTHETIC tests for experiments/lib/opencost_idle.py (SPEC-P7 scenario 2).
Run: python -I -m unittest discover -s tests/experiments -v
"""
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "experiments", "lib"))
import opencost_idle as oi  # noqa: E402


def build(d, series, alloc):
    os.makedirs(os.path.join(d, "prometheus"))
    os.makedirs(os.path.join(d, "opencost"))
    with open(os.path.join(d, "export_manifest.json"), "w", encoding="utf-8") as f:
        json.dump({"run_id": "SYN", "synthetic": True, "window": {"start_utc": "a", "end_utc": "b", "step_s": 30}}, f)
    with open(os.path.join(d, "prometheus", "opencost_node_hourly_cost.jsonl"), "w", encoding="utf-8") as f:
        for s in series:
            f.write(json.dumps({"metric": {"node": "node-x"}, "values": s}) + "\n")
    with open(os.path.join(d, "opencost", "allocation_namespace.json"), "w", encoding="utf-8") as f:
        json.dump(alloc, f)


class IdleTest(unittest.TestCase):
    def test_idle_is_node_cost_minus_allocation(self):
        d = tempfile.mkdtemp()
        # two nodes at 0.12 USD/h, 120 samples of 30 s each = 1 h -> node cost 0.24
        build(d, [[[i, "0.12"] for i in range(120)]] * 2,
              [{"tenant-a": {"totalCost": 0.05}, "kube-system": {"totalCost": 0.04}}])
        out = oi.idle(d)
        self.assertEqual((out["nodes"], out["node_cost_usd"], out["allocated_usd"], out["idle_usd"]),
                         (2, "0.24000", "0.09000", "0.15000"))
        self.assertEqual(out["idle_share"], "0.62500")
        self.assertIsNone(out["opencost_idle_row_usd"])

    def test_idle_row_of_a_new_export_is_not_counted_as_allocated(self):
        d = tempfile.mkdtemp()
        build(d, [[[i, "0.12"] for i in range(120)]],
              [{"tenant-a": {"totalCost": 0.05}, "__idle__": {"totalCost": 0.07}}])
        out = oi.idle(d)
        self.assertEqual((out["allocated_usd"], out["idle_usd"], out["opencost_idle_row_usd"]),
                         ("0.05000", "0.07000", "0.07000"))

    def test_missing_input_is_refused_not_zero(self):
        d = tempfile.mkdtemp()
        build(d, [], [{}])
        os.remove(os.path.join(d, "opencost", "allocation_namespace.json"))
        self.assertEqual(oi.main([d]), 4)
        d2 = tempfile.mkdtemp()
        build(d2, [], [{"tenant-a": {"totalCost": 0.05}}])
        with self.assertRaises(oi.Refused):  # no node series
            oi.idle(d2)


if __name__ == "__main__":
    unittest.main()
