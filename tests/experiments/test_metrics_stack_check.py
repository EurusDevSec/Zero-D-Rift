"""SYNTHETIC tests for experiments/lib/metrics_stack_check.py (SPEC-P7 scenario 1).
Run: python -I -m unittest discover -s tests/experiments -v
"""
import copy
import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "experiments", "lib"))
import metrics_stack_check as mc  # noqa: E402

IMG = "quay.io/example/x@sha256:" + "a" * 64  # SYNTHETIC


def pod(name, image=IMG, env=None, phase="Running"):
    return {"kind": "Pod", "metadata": {"name": name},
            "spec": {"containers": [{"name": "c", "image": image, "env": env or []}]}, "status": {"phase": phase}}


GOOD = [
    {"kind": "Deployment", "metadata": {"name": "prometheus-server"}},
    {"kind": "Deployment", "metadata": {"name": "prometheus-kube-state-metrics"}},
    {"kind": "DaemonSet", "metadata": {"name": "prometheus-prometheus-node-exporter"}},
    {"kind": "Deployment", "metadata": {"name": "opencost"}},
    {"kind": "ServiceAccount", "metadata": {"name": "opencost", "annotations": {"x": "y"}}},
    pod("prometheus-server-0"), pod("opencost-0"),
]


def result(items):
    return {cid: ok for cid, _, ok, _ in mc.check(items)}


class MetricsStackCheck(unittest.TestCase):
    def test_bounded_stack_passes(self):
        self.assertTrue(all(result(GOOD).values()))

    def test_each_violation_fails_its_own_check(self):
        cases = {
            "M1": [{"kind": "PersistentVolumeClaim", "metadata": {"name": "data"}}],
            "M2": [{"kind": "ServiceAccount", "metadata": {"name": "s", "annotations": {
                "eks.amazonaws.com/role-arn": "arn:aws:iam::123456789012:role/x"}}}],  # SYNTHETIC
            "M3": [pod("p", env=[{"name": "AWS_CONTAINER_CREDENTIALS_FULL_URI", "value": "http://x"}])],
            "M4": [{"kind": "StatefulSet", "metadata": {"name": "prometheus-alertmanager"}}],
            "M5": [pod("q", image="quay.io/example/x:v1")],
            "M6": [pod("r", phase="Pending")],
        }
        for cid, extra in cases.items():
            r = result(copy.deepcopy(GOOD) + extra)
            self.assertFalse(r[cid], cid)
            self.assertTrue(all(v for k, v in r.items() if k != cid), cid)

    def test_empty_namespace_is_not_a_pass(self):
        r = result([])
        self.assertFalse(r["M4"] or r["M5"] or r["M6"])

    def test_unreadable_input_exits_2(self):
        self.assertEqual(mc.main([os.path.join(os.path.dirname(__file__), "no-such-file.json")]), 2)


if __name__ == "__main__":
    unittest.main()
