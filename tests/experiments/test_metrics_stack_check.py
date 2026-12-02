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


def pod(name, image=IMG, env=None, phase="Running", owner=("ReplicaSet", "opencost-5d8f7c9b6"), init_image=None):
    meta = {"name": name}
    if owner:
        meta["ownerReferences"] = [{"kind": owner[0], "name": owner[1], "controller": True}]
    spec = {"containers": [{"name": "c", "image": image, "env": env or []}]}
    if init_image:
        spec["initContainers"] = [{"name": "i", "image": init_image}]
    return {"kind": "Pod", "metadata": meta, "spec": spec, "status": {"phase": phase}}


GOOD = [
    {"kind": "Deployment", "metadata": {"name": "prometheus-server"}},
    {"kind": "Deployment", "metadata": {"name": "prometheus-kube-state-metrics"}},
    {"kind": "DaemonSet", "metadata": {"name": "prometheus-prometheus-node-exporter"}},
    {"kind": "Deployment", "metadata": {"name": "opencost"}},
    {"kind": "ServiceAccount", "metadata": {"name": "opencost", "annotations": {"x": "y"}}},
    pod("prometheus-server-abc", owner=("ReplicaSet", "prometheus-server-7c9d8f6b5")),
    pod("node-exporter-x", owner=("DaemonSet", "prometheus-prometheus-node-exporter")),
    pod("opencost-abc", init_image=IMG),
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
            "M5": [pod("q", init_image="quay.io/example/init:v1")],  # unpinned init container (Copilot on #122)
            "M6": [pod("r", phase="Pending")],
        }
        for cid, extra in cases.items():
            r = result(copy.deepcopy(GOOD) + extra)
            self.assertFalse(r[cid], cid)
            self.assertTrue(all(v for k, v in r.items() if k != cid), cid)

    def test_pod_outside_an_approved_workload_fails_m4(self):
        # Copilot on #122: a standalone Pod or a Job's Pod must not pass M4.
        for owner in (None, ("Job", "debug-1"), ("ReplicaSet", "grafana-7c9d8f6b5"), ("StatefulSet", "prometheus-alertmanager")):
            r = result(copy.deepcopy(GOOD) + [pod("p", owner=owner)])
            self.assertFalse(r["M4"], owner)

    def test_empty_namespace_is_not_a_pass(self):
        r = result([])
        self.assertFalse(r["M4"] or r["M5"] or r["M6"])

    def test_unreadable_input_exits_2(self):
        self.assertEqual(mc.main([os.path.join(os.path.dirname(__file__), "no-such-file.json")]), 2)


if __name__ == "__main__":
    unittest.main()
