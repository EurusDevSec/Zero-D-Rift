"""recovery_state.py: target, configuration and RTO/RPO decisions (DRF-95)."""

import copy
import importlib.util
import pathlib
import unittest

PATH = pathlib.Path(__file__).resolve().parents[2] / "experiments/lib/recovery_state.py"
spec = importlib.util.spec_from_file_location("recovery_state", PATH)
rs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(rs)

NAME = "zero-drift-recovery-zdr-h6-20261204t010203z-001"
SOURCE = {
    "DBInstanceIdentifier": rs.SOURCE, "DBInstanceStatus": "available", "Endpoint": {"Address": "old"},
    "Engine": "postgres", "EngineVersion": "17.11", "DBInstanceClass": "db.t4g.micro", "StorageType": "gp3",
    "AllocatedStorage": 20, "DBSubnetGroup": {"DBSubnetGroupName": "zero-drift"},
    "VpcSecurityGroups": [{"VpcSecurityGroupId": "sg-lab"}],
    "DBParameterGroups": [{"DBParameterGroupName": "default.postgres17"}], "StorageEncrypted": True,
    "PubliclyAccessible": False, "MultiAZ": False, "BackupRetentionPeriod": 0, "DeletionProtection": False,
    "TagList": [rs.LAB_TAG, {"Key": "Project", "Value": "Zero-D-Rift"}],
}


def restored(**changes):
    return {**copy.deepcopy(SOURCE), "DBInstanceIdentifier": NAME, "Endpoint": {"Address": "new"}, **changes}


class Target(unittest.TestCase):
    def test_source(self):
        self.assertEqual(rs.check_source(SOURCE), [])

    def test_shared_database_is_refused_by_name_and_tag(self):
        bad = rs.check_source({**SOURCE, "DBInstanceIdentifier": "zero-drift-rag", "TagList": []})
        self.assertEqual(bad, ["name", "tag"])

    def test_missing_fields_are_refused(self):
        self.assertEqual(rs.check_source({}), ["name", "tag", "status", "endpoint"])


class Restored(unittest.TestCase):
    def test_same_configuration(self):
        self.assertEqual(rs.check_restored(SOURCE, restored(), NAME), [])

    def test_each_difference_is_named(self):
        cases = {
            "security groups": {"VpcSecurityGroups": [{"VpcSecurityGroupId": "sg-default"}]},
            "parameter group": {"DBParameterGroups": [{"DBParameterGroupName": "other"}]},
            "engine version": {"EngineVersion": "17.10"},
            "class": {"DBInstanceClass": "db.t4g.small"},
            "storage type": {"StorageType": "gp2"},
            "encryption": {"StorageEncrypted": False},
            "public access": {"PubliclyAccessible": True},
            "backup retention": {"BackupRetentionPeriod": 1},
            "deletion protection": {"DeletionProtection": True},
            "multi-az": {"MultiAZ": None},
            "status": {"DBInstanceStatus": "creating"},
            "tag": {"TagList": []},
            "endpoint": {"Endpoint": {"Address": "old"}},
        }
        for label, change in cases.items():
            with self.subTest(label):
                self.assertEqual(rs.check_restored(SOURCE, restored(**change), NAME), [label])

    def test_the_source_is_never_a_restored_instance(self):
        self.assertIn("name", rs.check_restored(SOURCE, SOURCE, rs.SOURCE))


def at(event, second, **more):
    return {"event": event, "utc": f"2026-12-04T01:{second // 60:02d}:{second % 60:02d}.000Z", **more}


GOOD = [at("incident", 60, secret_reload_seconds=5), at("asked_switch", 600), at("approved_switch", 630),
        at("app_healthy", 640), at("nonce_reported", 640),
        at("verified", 645, checksum="PASS", last_restored_ts="2026-12-04T01:00:15.000Z")]


class Result(unittest.TestCase):
    def test_rto_ends_at_the_latest_event(self):
        out = rs.result(GOOD)
        self.assertEqual((out["outcome"], out["rto_s"], out["rpo_s"]), ("PASS", 585.0, 45.0))
        self.assertEqual((out["approval_wait_in_rto_s"], out["secret_reload_seconds"], out["official"]), (30.0, 5, False))

    def test_checksum_fail_fails_the_trial_even_after_the_nonce(self):
        events = GOOD[:-1] + [at("verified", 645, checksum="FAIL", last_restored_ts="2026-12-04T01:00:15.000Z")]
        self.assertEqual((rs.result(events)["outcome"], rs.result(events)["rto_s"]), ("FAIL", None))

    def test_a_missing_event_fails(self):
        for i, event in enumerate(GOOD):
            if event["event"].endswith("_switch"):
                continue
            with self.subTest(event["event"]):
                self.assertEqual(rs.result(GOOD[:i] + GOOD[i + 1:])["outcome"], "FAIL")

    def test_impossible_clock_order_fails(self):
        events = [at("incident", 700)] + GOOD[1:]
        self.assertEqual(rs.result(events)["reason"], "clock order")


if __name__ == "__main__":
    unittest.main()
