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
NS = "prometheus-system"


def obj(kind, name, uid, owner=None, ns=NS, **extra):
    """owner = (kind, name, uid) of the controller, all SYNTHETIC."""
    meta = {"name": name, "namespace": ns, "uid": uid}
    if owner:
        meta["ownerReferences"] = [{"kind": owner[0], "name": owner[1], "uid": owner[2], "controller": True}]
    return {"kind": kind, "metadata": meta, **extra}


def pod(name, image=IMG, env=None, phase="Running", owner=("ReplicaSet", "opencost-5d8f7c9b6", "uid-rs-oc"),
        init_image=None, ns=NS):
    spec = {"containers": [{"name": "c", "image": image, "env": env or []}]}
    if init_image:
        spec["initContainers"] = [{"name": "i", "image": init_image}]
    return obj("Pod", name, "uid-pod-" + name, owner, ns, spec=spec, status={"phase": phase})


GOOD = [
    obj("Deployment", "prometheus-server", "uid-d-ps"),
    obj("ReplicaSet", "prometheus-server-7c9d8f6b5", "uid-rs-ps", ("Deployment", "prometheus-server", "uid-d-ps")),
    obj("Deployment", "prometheus-kube-state-metrics", "uid-d-ksm"),
    obj("DaemonSet", "prometheus-prometheus-node-exporter", "uid-ds-ne"),
    obj("Deployment", "opencost", "uid-d-oc"),
    obj("ReplicaSet", "opencost-5d8f7c9b6", "uid-rs-oc", ("Deployment", "opencost", "uid-d-oc")),
    obj("ServiceAccount", "opencost", "uid-sa"),
    pod("prometheus-server-abc", owner=("ReplicaSet", "prometheus-server-7c9d8f6b5", "uid-rs-ps")),
    pod("node-exporter-x", owner=("DaemonSet", "prometheus-prometheus-node-exporter", "uid-ds-ne")),
    pod("opencost-abc", init_image=IMG),
]


def result(items):
    return {cid: ok for cid, _, ok, _ in mc.check(items)}


class MetricsStackCheck(unittest.TestCase):
    def test_bounded_stack_passes(self):
        self.assertTrue(all(result(copy.deepcopy(GOOD)).values()))

    def test_each_violation_fails_its_own_check(self):
        cases = {
            "M1": [{"kind": "PersistentVolumeClaim", "metadata": {"name": "data"}}],
            "M2": [{"kind": "ServiceAccount", "metadata": {"name": "s", "annotations": {
                "eks.amazonaws.com/role-arn": "arn:aws:iam::123456789012:role/x"}}}],  # SYNTHETIC
            "M3": [pod("p", env=[{"name": "AWS_CONTAINER_CREDENTIALS_FULL_URI", "value": "http://x"}])],
            "M4": [obj("StatefulSet", "prometheus-alertmanager", "uid-ss-am")],
            "M5": [pod("q", init_image="quay.io/example/init:v1")],  # unpinned init container (Copilot on #122)
            "M6": [pod("r", phase="Pending")],
        }
        for cid, extra in cases.items():
            r = result(copy.deepcopy(GOOD) + extra)
            self.assertFalse(r[cid], cid)
            self.assertTrue(all(v for k, v in r.items() if k != cid), cid)

    def test_pod_outside_an_approved_workload_fails_m4(self):
        # Copilot on #122: a standalone Pod or a Job's Pod must not pass M4.
        for owner in (None, ("Job", "debug-1", "uid-job"),
                      ("StatefulSet", "prometheus-alertmanager", "uid-ss-am")):
            r = result(copy.deepcopy(GOOD) + [pod("p", owner=owner)])
            self.assertFalse(r["M4"], owner)

    def test_look_alike_replicaset_fails_m4(self):
        # Codex round 2: a standalone ReplicaSet named like an approved Deployment, and its Pod.
        extra = [obj("ReplicaSet", "prometheus-server-extra", "uid-rs-x"),
                 pod("p", owner=("ReplicaSet", "prometheus-server-extra", "uid-rs-x"))]
        self.assertFalse(result(copy.deepcopy(GOOD) + extra)["M4"])
        # the ReplicaSet alone, with no Pod yet
        self.assertFalse(result(copy.deepcopy(GOOD) + extra[:1])["M4"])

    def test_references_to_objects_that_do_not_exist_fail_m4(self):
        cases = [
            # ReplicaSet points to a Deployment with the right name but a UID that is not there
            [obj("ReplicaSet", "prometheus-server-1a2b3c", "uid-rs-y", ("Deployment", "prometheus-server", "uid-other")),
             pod("p", owner=("ReplicaSet", "prometheus-server-1a2b3c", "uid-rs-y"))],
            # Pod names a real ReplicaSet but with another UID
            [pod("p", owner=("ReplicaSet", "prometheus-server-7c9d8f6b5", "uid-other"))],
            # Pod names a DaemonSet that is not in the namespace
            [pod("p", owner=("DaemonSet", "prometheus-prometheus-node-exporter", "uid-ds-gone"))],
            # Pod in another namespace pointing at this namespace's ReplicaSet
            [pod("p", owner=("ReplicaSet", "opencost-5d8f7c9b6", "uid-rs-oc"), ns="opencost")],
        ]
        for extra in cases:
            self.assertFalse(result(copy.deepcopy(GOOD) + extra)["M4"], extra[-1]["metadata"])

    def test_empty_namespace_is_not_a_pass(self):
        r = result([])
        self.assertFalse(r["M4"] or r["M5"] or r["M6"])

    def test_unreadable_input_exits_2(self):
        self.assertEqual(mc.main([os.path.join(os.path.dirname(__file__), "no-such-file.json")]), 2)


if __name__ == "__main__":
    unittest.main()
