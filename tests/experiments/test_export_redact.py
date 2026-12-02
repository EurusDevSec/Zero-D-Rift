"""SYNTHETIC unit tests for experiments/lib/export_redact.py (SPEC-P7 T2.2).

Every input here is invented; no value comes from a real cluster or account.
Run: python -I -m unittest discover -s tests/experiments -v
"""
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "experiments", "lib"))
import export_redact as er  # noqa: E402


def dump(obj, path):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(obj, f)

SALT = b"synthetic-test-salt"
NODE = "ip-10-1-2-3.us-west-2.compute.internal"  # SYNTHETIC
PROVIDER = "aws:///us-west-2a/i-0abc1234def567890"  # SYNTHETIC
ACCOUNT = "123456789012"  # SYNTHETIC


class RedactTest(unittest.TestCase):
    def setUp(self):
        self.r = er.Redactor(salt=SALT, node_names=[NODE], secrets_=[PROVIDER, "10.1.2.3"])

    def test_node_pseudonym_is_stable_and_joinable(self):
        a = self.r.walk({"node": NODE})["node"]
        b = self.r.walk({"label_kubernetes_io_hostname": NODE})["label_kubernetes_io_hostname"]
        c = self.r.scrub(f"pod on {NODE}")
        self.assertRegex(a, r"^node-[0-9a-f]{8}$")
        self.assertEqual(a, b)
        self.assertEqual(c, f"pod on {a}")

    def test_new_salt_gives_new_pseudonym(self):
        other = er.Redactor(salt=b"another-salt")
        self.assertNotEqual(self.r.pseudo(NODE), other.pseudo(NODE))

    def test_identifier_keys_are_dropped(self):
        out = self.r.walk({"provider_id": PROVIDER, "providerID": PROVIDER, "uid": "u-1",
                           "pod_ip": "10.1.2.3", "namespace": "tenant-a"})
        self.assertEqual(out, {"namespace": "tenant-a"})

    def test_strings_are_scrubbed(self):
        text = f"arn:aws:iam::{ACCOUNT}:role/x i-0abc1234def567890 10.9.8.7 acct {ACCOUNT}"
        out = self.r.scrub(text)
        for bad in ("arn:aws", ACCOUNT, "i-0abc", "10.9.8.7"):
            self.assertNotIn(bad, out)

    def test_sample_values_are_kept_and_not_scanned(self):
        rec = {"metric": {"namespace": "tenant-a"}, "values": [[1795856164, "123456789012"]]}
        self.assertEqual(self.r.walk(rec)["values"], rec["values"])
        self.assertEqual(list(er.leaks(rec)), [])

    def test_leak_scan_finds_leftovers(self):
        kinds = {k for _, k, _ in er.leaks({"a": "10.0.0.1", "b": [ACCOUNT], "c": "x i-0123456789abcdef0"})}
        self.assertEqual(kinds, {"ipv4", "account-id", "ec2-instance"})
        self.assertEqual([k for _, k, _ in er.leaks({"x": "kind-node-a"}, literals=["kind-node-a"])],
                         ["cluster-literal"])

    def test_resource_ids_are_scrubbed_but_ami_stays(self):
        rec = {"metric": {"eks_amazonaws_com_sourceLaunchTemplateId": "lt-0123456789abcdef0",
                          "eks_amazonaws_com_nodegroup_image": "ami-0123456789abcdef0",
                          "note": "sg-0aaaaaaaaaaaaaaaa in vpc-0bbbbbbbbbbbbbbbb"}}  # SYNTHETIC
        out = self.r.walk(rec)["metric"]
        self.assertEqual(out["eks_amazonaws_com_sourceLaunchTemplateId"], "<redacted>")
        self.assertEqual(out["eks_amazonaws_com_nodegroup_image"], "ami-0123456789abcdef0")
        self.assertNotIn("sg-0", out["note"])
        self.assertEqual({k for _, k, _ in er.leaks(rec)}, {"aws-resource-id"})
        self.assertEqual(list(er.leaks(out)), [])

    def test_rescrub_rewrites_an_old_export_in_place(self):
        d = tempfile.mkdtemp()
        os.makedirs(os.path.join(d, "prometheus"))
        with open(os.path.join(d, "prometheus", "q.jsonl"), "w", encoding="utf-8") as f:
            f.write(json.dumps({"metric": {"node": "node-abcd1234", "x": "lt-0123456789abcdef0"},
                                "values": [[1, "123456789012"]]}) + "\n")
        dump({"redaction": {"patterns": ["ipv4"]}, "run_id": "SYN"}, os.path.join(d, "export_manifest.json"))
        self.assertEqual(er.main(["--rescrub", d]), 0)
        with open(os.path.join(d, "prometheus", "q.jsonl"), encoding="utf-8") as f:
            rec = json.loads(f.read())
        self.assertEqual(rec["metric"], {"node": "node-abcd1234", "x": "<redacted>"})  # pseudonym kept
        self.assertEqual(rec["values"], [[1, "123456789012"]])  # samples untouched
        man = er._load(os.path.join(d, "export_manifest.json"))
        self.assertIn("aws-resource-id", man["redaction"]["patterns"])
        self.assertIn("rescrubbed_at_utc", man["redaction"])

    def test_labels_named_value_or_values_are_scrubbed_and_scanned(self):
        # Codex review 02/12: a label called "value"/"values" was skipped like a sample.
        arn = f"arn:aws:iam::{ACCOUNT}:role/x"  # SYNTHETIC
        rec = {"metric": {"value": arn, "values": "lt-0123456789abcdef0"},
               "values": [[1795856164, ACCOUNT], [1795856194, "NaN"]], "value": [1795856164, "0.5"]}
        kinds = {k for _, k, _ in er.leaks(rec)}
        self.assertTrue({"arn", "aws-resource-id"} <= kinds)
        out = self.r.walk(rec)
        self.assertNotIn("arn:aws", json.dumps(out["metric"]))
        self.assertNotIn("lt-0", json.dumps(out["metric"]))
        self.assertEqual((out["values"], out["value"]), (rec["values"], rec["value"]))  # samples kept, 12 digits too
        self.assertEqual(list(er.leaks(out)), [])

    def test_only_sample_shaped_values_are_exempt(self):
        self.assertTrue(er.is_samples("values", [[1, "123456789012"], [2.5, "+Inf"]]))
        self.assertTrue(er.is_samples("value", [1, "0.25"]))
        for k, v in (("value", "10.1.2.3"), ("values", ["10.1.2.3"]), ("values", [[1, "10.1.2.3"]]),
                     ("value", {"a": 1}), ("values", [[True, "1"]]), ("other", [[1, "1"]])):
            self.assertFalse(er.is_samples(k, v), (k, v))

    def test_eks_label_names_are_not_leaks(self):
        self.assertEqual(list(er.leaks({"label_eks_amazonaws_com_capacity_type": "SPOT"})), [])

    def test_versions_are_not_ipv4(self):
        self.assertEqual(list(er.leaks({"helm_sh_chart": "prometheus-30.0.1", "v": "1.121.5"})), [])


class EndToEndTest(unittest.TestCase):
    """main() on a SYNTHETIC raw folder: writes when clean, refuses when not."""

    def build(self, raw, metric):
        dump({"items": [{"metadata": {"name": NODE}, "spec": {"providerID": PROVIDER},
                              "status": {"addresses": [{"type": "InternalIP", "address": "10.1.2.3"}]}}]}, os.path.join(raw, "nodes.json"))
        dump({"status": "success", "data": {"result": [{"metric": metric, "values": [[1, "0.5"]]}]}}, os.path.join(raw, "q.json"))
        dump({"code": 200, "data": [{"tenant-a": {"properties": {"node": NODE, "providerID": PROVIDER},
                                                       "totalCost": 0.01}}]}, os.path.join(raw, "a.json"))
        meta = {"run_id": "SYNTHETIC-1", "synthetic": True, "official": False,
                "window": {"start_utc": "2026-01-01T00:00:00Z", "end_utc": "2026-01-01T00:10:00Z", "step_s": 30},
                "exported_at_utc": "2026-01-01T00:11:00Z",
                "queries": [{"name": "q", "promql": "up", "raw": "q.json"}],
                "allocations": [{"aggregate": "namespace", "raw": "a.json"}]}
        dump(meta, os.path.join(raw, "meta.json"))

    def run_main(self, metric):
        with tempfile.TemporaryDirectory() as raw, tempfile.TemporaryDirectory() as out:
            self.build(raw, metric)
            rc = er.main(["--raw", raw, "--out", out, "--meta", os.path.join(raw, "meta.json")])
            written = sorted(os.path.relpath(os.path.join(d, f), out).replace("\\", "/")
                             for d, _, fs in os.walk(out) for f in fs)
            blob = ""
            for w in written:
                with open(os.path.join(out, w), encoding="utf-8") as f:
                    blob += f.read()
            return rc, written, blob

    def test_clean_export_is_written_without_identifiers(self):
        rc, written, blob = self.run_main({"node": NODE, "instance": "10.1.2.3:9100", "namespace": "tenant-a"})
        self.assertEqual(rc, 0)
        self.assertEqual(written, ["export_manifest.json", "opencost/allocation_namespace.json", "prometheus/q.jsonl"])
        for bad in (NODE, "10.1.2.3", "i-0abc", "us-west-2a/i-"):
            self.assertNotIn(bad, blob)
        self.assertIn('"synthetic":true', blob.replace(" ", ""))

    def test_value_labels_through_export_and_rescrub(self):
        # End to end (Codex review 02/12): export, then rescrub of an old export, then a scan.
        arn = f"arn:aws:iam::{ACCOUNT}:role/x"  # SYNTHETIC
        rc, written, blob = self.run_main({"value": arn, "values": "sg-0aaaaaaaaaaaaaaaa", "namespace": "tenant-a"})
        self.assertEqual(rc, 0)
        for bad in ("arn:aws", ACCOUNT, "sg-0a"):
            self.assertNotIn(bad, blob)
        d = tempfile.mkdtemp()
        os.makedirs(os.path.join(d, "prometheus"))
        old = {"metric": {"value": arn, "values": "vpc-0bbbbbbbbbbbbbbbb"},
               "values": [[1, "123456789012"], [31, "0.5"]]}
        with open(os.path.join(d, "prometheus", "q.jsonl"), "w", encoding="utf-8") as f:
            f.write(json.dumps(old) + "\n")
        dump({"redaction": {"patterns": []}, "run_id": "SYN"}, os.path.join(d, "export_manifest.json"))
        self.assertEqual(er.main(["--rescrub", d]), 0)
        with open(os.path.join(d, "prometheus", "q.jsonl"), encoding="utf-8") as f:
            rec = json.loads(f.read())
        self.assertNotIn("arn:aws", json.dumps(rec["metric"]))
        self.assertNotIn("vpc-0b", json.dumps(rec["metric"]))
        self.assertEqual(rec["values"], old["values"])  # samples untouched, 12-digit one included
        self.assertEqual(list(er.leaks(rec)), [])

    def test_failed_query_stops_the_export(self):
        with tempfile.TemporaryDirectory() as raw, tempfile.TemporaryDirectory() as out:
            self.build(raw, {})
            dump({"status": "error", "error": "bad"}, os.path.join(raw, "q.json"))
            with self.assertRaises(SystemExit):
                er.main(["--raw", raw, "--out", out, "--meta", os.path.join(raw, "meta.json")])
            self.assertEqual(os.listdir(out), [])


if __name__ == "__main__":
    unittest.main()
