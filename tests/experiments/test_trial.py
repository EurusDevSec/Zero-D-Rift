"""trial.py: bundle decisions, leak refusal, synthetic exclusion, nearest-rank p95 (SPEC-P8 P8-T4.1)."""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
LIB = os.path.join(HERE, "..", "..", "experiments", "lib")
sys.path.insert(0, LIB)
import trial  # noqa: E402

TRIAL = os.path.join(LIB, "trial.py")


def write(d, name, obj, lines=False):
    with open(os.path.join(d, name), "w", encoding="utf-8") as f:
        if lines:
            f.write("".join(json.dumps(x) + "\n" for x in obj))
        else:
            json.dump(obj, f)


def ev(t, at):
    return {"schema_version": "1.0", "run_id": "x", "event_at_utc": at, "event_type": t, "source": "harness",
            "status": "", "evidence_ref": "", "synthetic": False}


def bundle_dir(root, rid, exp="H1_RAG_PROVISIONING", end="2026-12-05T01:02:00Z", checks=None, official=True,
               data_class="OBSERVED", extra=None):
    d = os.path.join(root, rid)
    os.makedirs(d)
    facts = {"run_id": rid, "campaign_id": "test", "experiment_id": exp, "trial_number": 1,
             "data_class": data_class, "official": official, "workload": {"blueprint": "RAGSandbox"}}
    facts.update(extra or {})
    write(d, "facts.json", facts)
    evs = [ev("t0", "2026-12-05T01:00:00Z")] + ([ev("end", end)] if end else [])
    write(d, "events.jsonl", evs, lines=True)
    write(d, "acceptance.json", {"checks": checks or {"app_ready": "PASS", "db_query": "PASS"}})
    return d


def run(*args):
    return subprocess.run([sys.executable, "-I", TRIAL, *args], capture_output=True, text=True)


class Bundle(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp()

    def tearDown(self):
        shutil.rmtree(self.root)

    def manifest(self, d):
        self.assertEqual(run("bundle", d).returncode, 0)
        with open(os.path.join(d, "manifest.json"), encoding="utf-8") as f:
            return json.load(f)

    def test_pass_and_duration(self):
        m = self.manifest(bundle_dir(self.root, "zdr-h1-20261205T010000Z-001"))
        self.assertEqual((m["result_status"], m["result"]["duration_seconds"], m["inclusion_status"]), ("PASS", 120.0, "INCLUDED"))
        self.assertTrue(os.path.exists(os.path.join(self.root, "zdr-h1-20261205T010000Z-001", "hashes.sha256")))

    def test_over_timeout_is_failed_timeout_not_excluded(self):
        m = self.manifest(bundle_dir(self.root, "zdr-h1-20261205T010000Z-002", end="2026-12-05T01:20:00Z"))
        self.assertEqual((m["result_status"], m["inclusion_status"]), ("FAILED_TIMEOUT", "INCLUDED"))

    def test_no_end_is_timeout(self):
        m = self.manifest(bundle_dir(self.root, "zdr-h1-20261205T010000Z-003", end=None))
        self.assertEqual(m["result_status"], "FAILED_TIMEOUT")

    def test_failed_check(self):
        m = self.manifest(bundle_dir(self.root, "zdr-h1-20261205T010000Z-004", checks={"app_ready": "PASS", "db_query": "FAIL"}))
        self.assertEqual(m["result_status"], "FAILED_ACCEPTANCE")

    def test_never_seen_by_argo_has_no_t0(self):
        d = bundle_dir(self.root, "zdr-h1-20261205T010000Z-005", extra={"request_pushed_at_utc": "2026-12-05T00:59:00Z"})
        write(d, "events.jsonl", [], lines=True)
        m = self.manifest(d)
        self.assertEqual((m["result_status"], m["timestamps"]["t0_utc"]), ("FAILED_TIMEOUT", None))

    def test_warmup_is_excluded(self):
        m = self.manifest(bundle_dir(self.root, "zdr-h1-20261205T010000Z-006", official=False))
        self.assertEqual(m["exclusion_reason_code"], "WARMUP_NOT_OFFICIAL")

    def test_unregistered_exclusion_refused(self):
        d = bundle_dir(self.root, "zdr-h1-20261205T010000Z-007", extra={"exclusion_reason_code": "LOOKS_BAD"})
        self.assertEqual(run("bundle", d).returncode, 4)

    def test_leak_refuses_and_writes_no_manifest(self):
        d = bundle_dir(self.root, "zdr-h1-20261205T010000Z-008", extra={"note": "node i-0123456789abcdef0"})
        r = run("bundle", d)
        self.assertEqual(r.returncode, 3)
        self.assertNotIn("i-0123456789abcdef0", r.stderr)
        self.assertFalse(os.path.exists(os.path.join(d, "manifest.json")))

    def test_bad_run_id_refused(self):
        self.assertEqual(run("bundle", bundle_dir(self.root, "trial-1")).returncode, 4)

    def test_every_section8_group_present_with_nulls(self):
        m = self.manifest(bundle_dir(self.root, "zdr-h1-20261205T010000Z-009"))
        for g in ("source", "environment", "workload", "timestamps", "result", "cost", "evidence", "cleanup"):
            self.assertIn(g, m)
        self.assertIsNone(m["environment"]["az"])               # not read: null, never a guess
        self.assertIsNone(m["cleanup"]["orphan_count"])        # no inventory after: unknown, not 0
        self.assertEqual(m["evidence"]["redaction"]["marker_selftest"], "PASS")
        self.assertIn("facts.json", m["evidence"]["files_sha256"])

    def test_orphan_count_unknown_on_read_failed(self):
        d = bundle_dir(self.root, "zdr-h1-20261205T010000Z-010")
        write(d, "inventory-after.json", {"trial_ragsandboxes": 0, "trial_batchtrainingjobs": "READ_FAILED"})
        self.assertIsNone(self.manifest(d)["cleanup"]["orphan_count"])


class SecretScan(unittest.TestCase):
    """THREAT_MODEL T12. Secret-shaped samples are built at run time, so no such literal sits in the repository."""
    SAMPLES = {
        "synthetic-marker": trial.MARKER + "0123456789abcdef",
        "aws-access-key-id": "AKIA" + "Z" * 16,
        "aws-secret-key": "aws_secret_access_key = " + "a1B2" * 10,
        "private-key": "-----BEGIN " + "RSA PRIVATE KEY-----",
        "jwt": "eyJ" + "a" * 12 + "." + "b" * 12 + "." + "c" * 12,
        "github-token": "gh" + "p_" + "x" * 36,
        "password-value": '"pass' + 'word": "hunter22x"',
    }

    def setUp(self):
        self.root = tempfile.mkdtemp()

    def tearDown(self):
        shutil.rmtree(self.root)

    def test_each_secret_shape_is_found(self):
        for kind, text in self.SAMPLES.items():
            with self.subTest(kind=kind):
                self.assertIn(kind, trial.secret_hits(f"log {text} end"))

    def test_imds_address_is_not_an_identifier(self):
        """Pilot 09/12, F4: the suite names the metadata address; only that exact constant is allowed."""
        d = bundle_dir(self.root, "zdr-suite-20261209T044756Z-001")
        imds = ".".join(["169", "254", "169", "254"])
        path = os.path.join(d, "acceptance-suite.json")
        with open(path, "w", encoding="utf-8") as f:
            json.dump({"cases": [{"id": "T06-metadata", "evidence": f"curl http://{imds}/latest/meta-data timed out"}]}, f)
        self.assertEqual(trial.scan(d), [])
        for other in (".".join(["169", "254", "169", "253"]), ".".join(["10", "0", "11", "7"]),
                      imds + " then " + ".".join(["10", "0", "11", "8"])):
            with self.subTest(other=other):
                with open(path, "w", encoding="utf-8") as f:
                    json.dump({"cases": [{"id": "T06-metadata", "evidence": f"peer {other}"}]}, f)
                self.assertIn("ipv4", [h[2] for h in trial.scan(d)])

    def test_marker_selftest_passes(self):
        self.assertEqual(trial.marker_selftest(), "PASS")

    def test_secret_in_any_file_quarantines_the_bundle(self):
        d = bundle_dir(self.root, "zdr-h1-20261205T010000Z-020")
        with open(os.path.join(d, "probe.log"), "w", encoding="utf-8") as f:
            f.write("connect " + self.SAMPLES["password-value"] + "\n")
        q = os.path.join(self.root, "raw", "quarantined-bundle")
        r = run("bundle", d, "--quarantine", q)
        self.assertEqual(r.returncode, 3)
        self.assertNotIn("hunter22x", r.stderr + r.stdout)
        self.assertEqual(os.listdir(d), ["QUARANTINED.json"])
        self.assertTrue(os.path.exists(os.path.join(q, "probe.log")))
        with open(os.path.join(d, "QUARANTINED.json"), encoding="utf-8") as f:
            qj = json.load(f)
        self.assertEqual((qj["files"], qj["kinds"]), (["probe.log"], ["password-value"]))

    def test_digest_with_twelve_digits_is_not_an_account_id(self):
        sha = "ab" * 26 + "9" * 12          # 64 hex characters ending in a 12-digit run
        d = bundle_dir(self.root, "zdr-h1-20261205T010000Z-021",
                       extra={"source": {"commit_sha": sha[:40], "versions": {"x": "x@sha256:" + sha}}})
        self.assertEqual(run("bundle", d).returncode, 0)

    def test_bare_account_id_still_refused(self):
        d = bundle_dir(self.root, "zdr-h1-20261205T010000Z-022", extra={"note": "acct " + "9" * 12})
        self.assertEqual(run("bundle", d).returncode, 3)


class Analyze(unittest.TestCase):
    def test_p95_nearest_rank(self):
        self.assertEqual(trial.p95(list(range(1, 21))), 19)
        self.assertEqual(trial.p95([5]), 5)
        self.assertIsNone(trial.p95([]))

    def test_synthetic_never_counts(self):
        root = tempfile.mkdtemp()
        try:
            self.assertEqual(run("synth", os.path.join(root, "runs")).returncode, 0)
            self.assertEqual(run("analyze", os.path.join(root, "runs"), os.path.join(root, "out")).returncode, 0)
            with open(os.path.join(root, "out", "summary_by_experiment.csv"), encoding="utf-8") as f:
                rows = f.read().splitlines()[1:]
            self.assertTrue(rows and all(",0,0,0,0/0," in r for r in rows), rows)
        finally:
            shutil.rmtree(root)

    def test_decisions_need_the_minimum_sample(self):
        root = tempfile.mkdtemp()
        try:
            for i in range(1, 4):
                self.assertEqual(run("bundle", bundle_dir(root, f"zdr-h1-20261205T01000{i}Z-00{i}")).returncode, 0)
            run("analyze", root, os.path.join(root, "out"))
            with open(os.path.join(root, "out", "hypothesis_decisions.json"), encoding="utf-8") as f:
                d = json.load(f)
            self.assertEqual((d["H1"]["decision"], d["H1"]["included"], d["H1"]["p95"]), ("INCONCLUSIVE", 3, 120.0))
        finally:
            shutil.rmtree(root)

    def test_pair_unattributed_is_incomplete(self):
        ms = [{"data_class": "OBSERVED", "h5_pair_id": "P1", "result_status": "PASS", "cost_attribution": "UNATTRIBUTED",
               "capacity_type": "spot", "workload": {"blueprint": "BatchTrainingJob"},
               "cost": {"variable_compute_usd_gross": "0.01"}},
              {"data_class": "OBSERVED", "h5_pair_id": "P1", "result_status": "PASS", "cost_attribution": "MATCHED",
               "workload": {"blueprint": "manual-baseline"}, "cost": {"variable_compute_usd_gross": "0.09"}}]
        self.assertEqual(trial.pair_rows(ms)[0]["h5_pair_class"], "INCOMPLETE")
        ms[0]["cost_attribution"] = "MATCHED"
        r = trial.pair_rows(ms)[0]
        self.assertEqual((r["h5_pair_class"], round(r["pair_ratio"], 4)), ("SPOT", 0.8889))


    def pair(self, official=True, incl="INCLUDED"):
        return [{"data_class": "OBSERVED", "h5_pair_id": "P1", "result_status": "PASS", "cost_attribution": "MATCHED",
                 "capacity_type": "spot", "workload": {"blueprint": "BatchTrainingJob"}, "official": official,
                 "inclusion_status": incl, "cost": {"variable_compute_usd_gross": "0.01"}},
                {"data_class": "OBSERVED", "h5_pair_id": "P1", "result_status": "PASS", "cost_attribution": "MATCHED",
                 "workload": {"blueprint": "manual-baseline"}, "official": official, "inclusion_status": incl,
                 "cost": {"variable_compute_usd_gross": "0.09"}}]

    def test_warmup_pairs_never_reach_h5(self):
        # Review H3: five warm-up pairs gave H5 PASS before.
        ms = []
        for i in range(5):
            for m in self.pair(official=False, incl="EXCLUDED"):
                ms.append(dict(m, h5_pair_id=f"P{i}"))
        rows = trial.pair_rows(ms)
        self.assertFalse(any(r["official"] for r in rows))
        d = trial.decisions([], rows)["H5"]
        self.assertEqual((d["pairs_run"], d["decision"]), (0, "INCONCLUSIVE"))

    def test_two_arms_of_one_kind_are_refused(self):
        ms = self.pair() + [self.pair()[0]]
        with self.assertRaises(trial.Refused):
            trial.pair_rows(ms)


class Abort(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp()

    def tearDown(self):
        shutil.rmtree(self.root)

    def load(self, d):
        with open(os.path.join(d, "manifest.json"), encoding="utf-8") as f:
            return json.load(f)

    def test_aborted_after_t0_is_failed_unknown_and_excluded(self):
        d = bundle_dir(self.root, "zdr-h1-20261205T010000Z-001", end=None,
                       extra={"harness_aborted": True, "exclusion_reason_code": "EVIDENCE_PIPELINE_FAILURE"})
        self.assertEqual(run("bundle", d).returncode, 0)
        m = self.load(d)
        self.assertEqual((m["result_status"], m["inclusion_status"], m["exclusion_reason_code"]),
                         ("FAILED_UNKNOWN", "EXCLUDED", "EVIDENCE_PIPELINE_FAILURE"))

    def test_end_before_t0_is_refused(self):
        d = bundle_dir(self.root, "zdr-h1-20261205T010000Z-002", end="2026-12-05T00:59:00Z")
        self.assertNotEqual(run("bundle", d).returncode, 0)

    def test_no_checks_is_refused(self):
        d = bundle_dir(self.root, "zdr-h1-20261205T010000Z-003")
        write(d, "acceptance.json", {"checks": {}})
        self.assertNotEqual(run("bundle", d).returncode, 0)

    def test_analyze_refuses_a_trial_without_manifest(self):
        # Review H6: a run that died must not vanish from the denominators.
        bundle_dir(self.root, "zdr-h1-20261205T010000Z-004")
        r = run("analyze", self.root, os.path.join(self.root, "out"))
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("no manifest", r.stderr + r.stdout)


if __name__ == "__main__":
    unittest.main()
