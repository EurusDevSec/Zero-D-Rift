"""Tests for experiments/lib/drift_state.py (DRF-93, SPEC-P8 P8-T2 B)."""
import json
import os
import sys
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "experiments", "lib"))
import drift_state as ds  # noqa: E402

LAB = [{"Key": "zero-drift.io/lab", "Value": "drift-sg"}]


def rule(rid, port=5432, cidr="192.168.250.0/24", tags=LAB, egress=False, proto="tcp"):
    return {"SecurityGroupRuleId": rid, "IsEgress": egress, "IpProtocol": proto,
            "FromPort": port, "ToPort": port, "CidrIpv4": cidr, "Tags": tags}


def reply(*rules):
    return {"SecurityGroupRules": list(rules)}


def poll(at, state):
    s = dict(state)
    s["desired"] = ds.desired(s)
    s["at_utc"] = at
    return s


class ManifestMatches(unittest.TestCase):
    def test_declared_rule_equals_the_gitops_manifest(self):
        import yaml
        path = os.path.join(ROOT, "gitops", "drift-lab", "lab", "security-group.yaml")
        with open(path, encoding="utf-8") as f:
            docs = [d for d in yaml.safe_load_all(f) if d]
        fp = next(d for d in docs if d["kind"] == "SecurityGroupIngressRule")["spec"]["forProvider"]
        self.assertEqual({"protocol": fp["ipProtocol"], "from": fp["fromPort"], "to": fp["toPort"],
                          "cidr": fp["cidrIpv4"]}, ds.DECLARED)
        self.assertEqual(fp["tags"][ds.LAB_TAG[0]], ds.LAB_TAG[1])

    def test_mutations_use_private_sources_outside_the_declared_one(self):
        import ipaddress
        for c in (ds.M1_RULE["cidr"], ds.M3_CIDR):
            net = ipaddress.ip_network(c)
            self.assertTrue(net.subnet_of(ipaddress.ip_network("192.168.0.0/16")))
            self.assertFalse(net.overlaps(ipaddress.ip_network(ds.DECLARED["cidr"])))


class Classify(unittest.TestCase):
    def test_only_the_declared_rule_is_desired(self):
        st = ds.classify(reply(rule("sgr-a")))
        self.assertTrue(ds.desired(st))
        self.assertEqual(st["declared_aliases"], ["declared-1"])

    def test_m1_foreign_rule_breaks_desired(self):
        st = ds.classify(reply(rule("sgr-a"), rule("sgr-x", 8443, "192.168.251.0/24", tags=[])))
        self.assertFalse(ds.desired(st))
        self.assertTrue(st["m1_rule_present"])
        self.assertEqual(st["foreign_count"], 1)

    def test_m2_revoked_rule_breaks_desired(self):
        self.assertFalse(ds.desired(ds.classify(reply())))

    def test_m3_changed_source_is_foreign_and_declared_missing(self):
        st = ds.classify(reply(rule("sgr-a", cidr=ds.M3_CIDR)))
        self.assertFalse(st["declared_present"])
        self.assertEqual(st["foreign_count"], 1)

    def test_declared_spec_without_lab_tag_is_not_declared(self):
        self.assertFalse(ds.classify(reply(rule("sgr-a", tags=[])))["declared_present"])

    def test_egress_is_counted_apart(self):
        st = ds.classify(reply(rule("sgr-a"), rule("sgr-e", egress=True, proto="-1", cidr="0.0.0.0/0")))
        self.assertTrue(ds.desired(st))
        self.assertEqual(st["egress_count"], 1)

    def test_no_aws_id_in_output(self):
        out = json.dumps(ds.classify(reply(rule("sgr-0123456789abcdef0"), rule("sgr-0fedcba987654321f", 8443))))
        self.assertNotIn("sgr-", out)

    def test_aliases_persist_and_a_replaced_rule_gets_a_new_alias(self):
        aliases = {}
        ds.classify(reply(rule("sgr-a")), aliases)
        st = ds.classify(reply(rule("sgr-b")), aliases)
        self.assertEqual(st["declared_aliases"], ["declared-2"])


class Target(unittest.TestCase):
    def test_m1_has_no_target(self):
        self.assertIsNone(ds.target(reply(rule("sgr-a")), "M1"))

    def test_m2_m3_target_the_declared_rule(self):
        r = reply(rule("sgr-a"), rule("sgr-x", 8443, tags=[]))
        self.assertEqual(ds.target(r, "M2"), "sgr-a")
        self.assertEqual(ds.target(r, "M3"), "sgr-a")

    def test_refuses_without_exactly_one_declared_rule(self):
        with self.assertRaises(ValueError):
            ds.target(reply(), "M2")
        with self.assertRaises(ValueError):
            ds.target(reply(rule("sgr-a"), rule("sgr-b")), "M3")


GOOD = {"declared_present": True, "declared_aliases": ["declared-1"], "foreign_count": 0}
M1ON = {"declared_present": True, "declared_aliases": ["declared-1"], "foreign_count": 1}
GONE = {"declared_present": False, "declared_aliases": [], "foreign_count": 0}
BACK = {"declared_present": True, "declared_aliases": ["declared-2"], "foreign_count": 0}


class Summarize(unittest.TestCase):
    T = "2026-12-03T10:00:00.000Z"

    def test_corrected(self):
        polls = [poll("2026-12-03T09:59:55Z", GOOD), poll("2026-12-03T10:00:05Z", M1ON),
                 poll("2026-12-03T10:01:05Z", GOOD), poll("2026-12-03T10:02:05Z", GOOD)]
        r = ds.summarize(polls, "M1", self.T, 600)
        self.assertEqual(r["outcome"], "CORRECTED")
        self.assertEqual(r["duration_s"], 65.0)
        self.assertEqual(r["repeat_corrections"], 0)

    def test_poll_before_the_change_is_not_a_correction(self):
        polls = [poll("2026-12-03T10:00:01Z", GOOD), poll("2026-12-03T10:00:06Z", M1ON), poll("2026-12-03T10:00:30Z", GOOD)]
        self.assertEqual(ds.summarize(polls, "M1", self.T, 600)["end_utc"], "2026-12-03T10:00:30Z")

    def test_not_corrected(self):
        polls = [poll("2026-12-03T10:00:05Z", M1ON), poll("2026-12-03T10:10:05Z", M1ON)]
        r = ds.summarize(polls, "M1", self.T, 600)
        self.assertEqual(r["outcome"], "NOT_CORRECTED")
        self.assertIsNone(r["duration_s"])

    def test_failed_read_after_t0_is_read_failed_not_corrected(self):
        # Review H8: a watch period with failed reads must never come out CORRECTED.
        polls = [poll("2026-12-03T10:00:05Z", M1ON), poll("2026-12-03T10:01:05Z", GOOD),
                 {"at_utc": "2026-12-03T10:02:05Z", "read_failed": True}]
        r = ds.summarize(polls, "M1", self.T, 600)
        self.assertEqual((r["outcome"], r["read_failures"]), ("READ_FAILED", 1))

    def test_failed_reads_are_not_states(self):
        polls = [{"at_utc": "2026-12-03T10:00:02Z", "read_failed": True}, poll("2026-12-03T10:00:05Z", M1ON)]
        r = ds.summarize(polls, "M1", self.T, 600)
        self.assertEqual((r["polls"], r["mutation_seen"], r["outcome"]), (1, True, "READ_FAILED"))

    def test_mutation_never_seen(self):
        self.assertEqual(ds.summarize([poll("2026-12-03T10:00:05Z", GOOD)], "M1", self.T, 600)["outcome"],
                         "MUTATION_NOT_OBSERVED")

    def test_after_stop(self):
        polls = [poll("2026-12-03T10:00:05Z", GONE), poll("2026-12-03T10:11:00Z", BACK)]
        self.assertEqual(ds.summarize(polls, "M2", self.T, 600)["outcome"], "CORRECTED_AFTER_STOP")

    def test_loop_shows_as_repeat_and_new_rule_aliases(self):
        polls = [poll("2026-12-03T10:00:05Z", GONE), poll("2026-12-03T10:01:00Z", BACK),
                 poll("2026-12-03T10:02:00Z", GONE),
                 poll("2026-12-03T10:03:00Z", dict(BACK, declared_aliases=["declared-3"]))]
        r = ds.summarize(polls, "M2", self.T, 600)
        self.assertEqual(r["outcome"], "CORRECTED_THEN_DIVERGED")
        self.assertEqual(r["repeat_corrections"], 1)
        self.assertEqual(r["declared_rule_aliases"], ["declared-2", "declared-3"])

    def test_cadence_is_measured_from_poll_times(self):
        # DRF-98: the window loop ran at 7-8 s for a nominal 5 s; the result must show it.
        polls = [poll("2026-12-03T09:59:57Z", GOOD), poll("2026-12-03T10:00:00.800Z", M1ON),
                 poll("2026-12-03T10:00:05.800Z", M1ON), poll("2026-12-03T10:00:13.300Z", GOOD),
                 poll("2026-12-03T10:00:18.300Z", GOOD)]
        r = ds.summarize(polls, "M1", self.T, 600, 5)
        self.assertEqual(r["poll_interval_nominal_s"], 5)
        self.assertEqual(r["first_poll_after_t0_s"], 0.8)   # polls before t0 do not count
        self.assertEqual(r["poll_gap_max_s"], 7.5)
        self.assertEqual(r["poll_gap_median_s"], 5.0)

    def test_end_bracket_is_the_gap_before_the_end(self):
        # Pilot 09/12, F5: a 45 s stall right after t0 hid when the rule came back; end_bracket_s states it.
        polls = [poll("2026-12-03T10:00:01Z", M1ON), poll("2026-12-03T10:00:46Z", M1ON),
                 poll("2026-12-03T10:00:51Z", GOOD), poll("2026-12-03T10:00:56Z", GOOD)]
        r = ds.summarize(polls, "M1", self.T, 600, 5)
        self.assertEqual((r["end_utc"], r["end_bracket_s"], r["poll_gap_max_s"]), ("2026-12-03T10:00:51Z", 5.0, 45.0))
        stalled = [polls[0], poll("2026-12-03T10:00:46Z", GOOD)]
        self.assertEqual(ds.summarize(stalled, "M1", self.T, 600, 5)["end_bracket_s"], 45.0)
        self.assertIsNone(ds.summarize([poll("2026-12-03T10:00:05Z", M1ON)], "M1", self.T, 600)["end_bracket_s"])

    def test_cadence_with_one_poll_has_no_gap(self):
        r = ds.summarize([poll("2026-12-03T10:00:05Z", GOOD)], "M1", self.T, 600)
        self.assertEqual(r["first_poll_after_t0_s"], 5.0)
        self.assertIsNone(r["poll_gap_max_s"])
        self.assertIsNone(r["poll_interval_nominal_s"])


class EventsAndLogs(unittest.TestCase):
    def test_events_keep_lab_objects_after_since(self):
        ev = {"items": [
            {"involvedObject": {"kind": "SecurityGroupIngressRule", "name": "drift-lab-declared"},
             "lastTimestamp": "2026-12-03T10:01:00Z", "type": "Normal", "reason": "CreatedExternalResource"},
            {"involvedObject": {"kind": "SecurityGroup", "name": "drift-lab"},
             "lastTimestamp": "2026-12-03T09:00:00Z", "type": "Normal", "reason": "old"},
            {"involvedObject": {"kind": "Pod", "name": "x"}, "lastTimestamp": "2026-12-03T10:02:00Z", "reason": "Pulled"}]}
        out = ds.events(ev, "2026-12-03T10:00:00Z")
        self.assertEqual([e["reason"] for e in out], ["CreatedExternalResource"])

    def test_loglines_first_time_per_pattern_without_text(self):
        text = "\n".join([
            '{"level":"debug","ts":"2026-12-03T10:00:30.100Z","msg":"External resource differs from desired state","name":"drift-lab","diff":"sg-0123456789abcdef0"}',
            '{"level":"debug","ts":"2026-12-03T10:00:31Z","msg":"Successfully requested update of external resource","name":"drift-lab"}',
            '{"level":"debug","ts":"2026-12-03T09:59:00Z","msg":"Successfully requested update of external resource","name":"drift-lab"}',
            '{"level":"debug","ts":"2026-12-03T10:00:32Z","msg":"Successfully requested update of external resource","name":"other"}'])
        out = ds.loglines(text, "2026-12-03T10:00:00Z")
        self.assertEqual(out, {"observed_not_up_to_date": "2026-12-03T10:00:30.100Z",
                               "update_requested": "2026-12-03T10:00:31.000Z"})
        self.assertNotIn("sg-", json.dumps(out))


class Result(unittest.TestCase):
    def test_detection_is_the_first_signal_after_t0_within_stop(self):
        summ = ds.summarize([poll("2026-12-03T10:00:05Z", M1ON), poll("2026-12-03T10:01:05Z", GOOD)],
                            "M1", "2026-12-03T10:00:00Z", 600)
        ev = [{"at_utc": "2026-12-03T10:00:50.000Z", "reason": "UpdatedExternalResource"}]
        logs = {"observed_not_up_to_date": "2026-12-03T10:00:40.000Z",
                "observed_up_to_date": "2026-12-03T10:00:10.000Z"}
        r = ds.result(summ, ev, logs, 600)
        self.assertEqual(r["detection_source"], "log:observed_not_up_to_date")
        self.assertEqual(r["detection_s"], 40.0)
        self.assertEqual(r["t0_source"], "mutation_response")

    def test_no_signal_means_null_detection(self):
        summ = ds.summarize([poll("2026-12-03T10:00:05Z", M1ON)], "M1", "2026-12-03T10:00:00Z", 600)
        r = ds.result(summ, [], {"update_requested": "2026-12-03T10:20:00.000Z"}, 600)
        self.assertIsNone(r["detection_utc"])


class Params(unittest.TestCase):
    def test_params_and_foreign(self):
        self.assertEqual(ds.params().split(), ["8443", "192.168.251.0/24", "192.168.252.0/24", "5432"])
        r = reply(rule("sgr-a"), rule("sgr-x", 8443, "192.168.251.0/24", tags=[]),
                  rule("sgr-e", egress=True, proto="-1", cidr="0.0.0.0/0"))
        self.assertEqual(ds.foreign_ids(r), ["sgr-x"])


class Cli(unittest.TestCase):
    def test_classify_with_alias_file(self):
        import io
        from contextlib import redirect_stdout
        with tempfile.TemporaryDirectory() as d:
            f = os.path.join(d, "aliases.json")
            for rid, want in (("sgr-a", "declared-1"), ("sgr-b", "declared-2")):
                sys.stdin = io.StringIO(json.dumps(reply(rule(rid))))
                buf = io.StringIO()
                with redirect_stdout(buf):
                    self.assertEqual(ds.main(["classify", "--aliases", f, "--at", "2026-12-03T10:00:00Z"]), 0)
                self.assertEqual(json.loads(buf.getvalue())["declared_aliases"], [want])
            sys.stdin = sys.__stdin__


if __name__ == "__main__":
    unittest.main()
