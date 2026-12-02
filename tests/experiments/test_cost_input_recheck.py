"""SYNTHETIC tests for experiments/lib/cost_input_recheck.py (SPEC-P7 scenario 3).
Run: python -I -m unittest discover -s tests/experiments -v
"""
import copy
import json
import os
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "experiments", "lib"))
import cost_input_recheck as cr  # noqa: E402

# All identifiers below are SYNTHETIC.
SPOT_ID, OD_ID, LT_ID = "i-0aaaaaaaaaaaaaaa1", "i-0aaaaaaaaaaaaaaa2", "lt-0aaaaaaaaaaaaaaa3"


def ct(name, time, rq=None, rs=None, error=None):
    c = {"eventName": name, "eventTime": time, "requestParameters": rq, "responseElements": rs}
    if error:
        c["errorCode"] = error
    return {"CloudTrailEvent": json.dumps(c)}


def run_event(time, iid, lifecycle, zone, tags, bdm=None, lt=None):
    rq = {"tagSpecificationSet": {"items": [{"resourceType": "instance",
                                             "tags": [{"key": k, "value": v} for k, v in tags.items()]}]}}
    if bdm:
        rq["blockDeviceMapping"] = {"items": [{"ebs": {"volumeSize": bdm, "volumeType": "gp3"}}]}
    if lt:
        rq["launchTemplate"] = {"launchTemplateId": lt}
    item = {"instanceId": iid, "instanceType": "m5.large", "placement": {"availabilityZone": zone}}
    if lifecycle:
        item["instanceLifecycle"] = lifecycle
    return ct("RunInstances", time, rq, {"instancesSet": {"items": [item]}})


def od_products(usd, unit="Hrs", usagetype=None):
    item = {"product": {"attributes": {"usagetype": usagetype or "BoxUsage:m5.large"}},
            "terms": {"OnDemand": {"t": {"priceDimensions": {"d": {"unit": unit, "pricePerUnit": {"USD": usd}}}}}}}
    return {"PriceList": [json.dumps(item)]}


SPOT = [{"InstanceType": "m5.large", "AvailabilityZone": "us-east-1a", "Timestamp": "2026-01-01T00:00:00+00:00",
         "SpotPrice": "0.043200"}]


def raw_dir():
    d = tempfile.mkdtemp()
    files = {
        "collected_at.txt": "2026-01-01T12:00:00Z\n",
        "ct.RunInstances.json": {"Events": [
            run_event("2026-01-01T01:00:00Z", SPOT_ID, "spot", "us-east-1a", {"karpenter.sh/nodepool": "batch-spot"},
                      lt=LT_ID),
            run_event("2026-01-01T02:00:00Z", OD_ID, None, "us-east-1b", {"zero-drift.io/role": "baseline"}, bdm=20),
            ct("RunInstances", "2026-01-01T01:30:00Z", {}, None, error="Client.DryRunOperation")]},
        "ct.TerminateInstances.json": {"Events": [
            ct("TerminateInstances", "2026-01-01T01:07:00Z", {}, {"instancesSet": {"items": [{"instanceId": SPOT_ID}]}}),
            ct("TerminateInstances", "2026-01-01T03:00:00Z", {}, {"instancesSet": {"items": [{"instanceId": OD_ID}]}})]},
        "ct.CreateLaunchTemplate.json": {"Events": [ct(
            "CreateLaunchTemplate", "2026-01-01T00:59:57Z",
            {"CreateLaunchTemplateRequest": {"LaunchTemplateData": {"BlockDeviceMapping": {
                "Ebs": {"VolumeType": "gp3", "VolumeSize": 20}, "DeviceName": "/dev/xvda"}}}},
            {"CreateLaunchTemplateResponse": {"launchTemplate": {"launchTemplateId": LT_ID}}})]},
        "spot.m5.large.us-east-1a.json": {"SpotPriceHistory": SPOT},
        "od.m5.large.json": od_products("0.0960000000"),
        "ebs.gp3.json": od_products("0.0800000000", "GB-Mo", "EBS:VolumeUsage.gp3"),
    }
    for name, body in files.items():
        with open(os.path.join(d, name), "w", encoding="utf-8") as f:
            f.write(body if isinstance(body, str) else json.dumps(body))
    return d


def cost_input(alias, capacity, zone, launch, end, spot=True):
    return {"run_id": "SYN-" + alias, "synthetic": True,
            "instances": [{"alias": alias, "instance_type": "m5.large", "capacity_type": capacity, "zone": zone,
                           "launch_utc": launch, "termination_utc": end, "volume_gb": "20"}],
            "prices": {"ebs_gp3_usd_per_gb_month": "0.08",
                       "on_demand": {"m5.large": {"usd_per_hour": "0.0960000000"}},
                       "spot": [{"instance_type": "m5.large", "zone": "us-east-1a", "from_utc": "2026-01-01T00:00:00Z",
                                 "usd_per_hour": "0.043200"}] if spot else []}}


SMOKE = cost_input("batch-1", "spot", "us-east-1a", "2026-01-01T01:00:00Z", "2026-01-01T01:07:00Z")
BASE = cost_input("baseline-1", "on-demand", "us-east-1b", "2026-01-01T02:00:00Z", "2026-01-01T03:00:00Z", spot=False)


class Recheck(unittest.TestCase):
    def setUp(self):
        self.raw, self.out = raw_dir(), tempfile.mkdtemp()

    def tearDown(self):
        shutil.rmtree(self.raw, ignore_errors=True)
        shutil.rmtree(self.out, ignore_errors=True)

    def write(self, doc, name):
        p = os.path.join(self.out, name)
        with open(p, "w", encoding="utf-8") as f:
            json.dump(doc, f)
        return p

    def run_main(self, *docs):
        return cr.main([self.raw] + [self.write(d, f"ci{i}.json") for i, d in enumerate(docs)])

    def test_inputs_found_again_match_and_are_hashed(self):
        out = cr.recheck(self.raw, [self.write(SMOKE, "a.json"), self.write(BASE, "b.json")])
        self.assertEqual(out["result"], "MATCH")
        self.assertEqual(out["collected_at_utc"], "2026-01-01T12:00:00Z")
        self.assertEqual(len(out["raw_sha256"]), 7)
        self.assertTrue(all(len(h) == 64 for h in out["raw_sha256"].values()))
        self.assertNotIn(SPOT_ID, json.dumps(out))  # no instance id in the output
        self.assertNotIn(LT_ID, json.dumps(out))

    def test_any_difference_is_a_mismatch(self):
        cases = []
        for key, value in (("termination_utc", "2026-01-01T01:08:00Z"), ("zone", "us-east-1b"),
                           ("volume_gb", "30"), ("capacity_type", "on-demand")):
            doc = copy.deepcopy(SMOKE)
            doc["instances"][0][key] = value
            cases.append(doc)
        doc = copy.deepcopy(SMOKE)
        doc["prices"]["spot"][0]["usd_per_hour"] = "0.040000"
        cases.append(doc)
        doc = copy.deepcopy(SMOKE)
        doc["prices"]["on_demand"]["m5.large"]["usd_per_hour"] = "0.1"
        cases.append(doc)
        doc = copy.deepcopy(SMOKE)
        doc["prices"]["ebs_gp3_usd_per_gb_month"] = "0.1"
        cases.append(doc)
        doc = copy.deepcopy(SMOKE)
        doc["prices"]["spot"] = []  # a Spot run with no Spot price is not a match
        cases.append(doc)
        doc = copy.deepcopy(BASE)
        doc["instances"][0]["alias"] = "batch-1"  # role differs from the tags
        cases.append(doc)
        for doc in cases:
            self.assertEqual(self.run_main(doc), 1, doc["instances"][0])

    def test_missing_input_is_refused(self):
        os.remove(os.path.join(self.raw, "collected_at.txt"))
        self.assertEqual(self.run_main(SMOKE), 4)
        self.raw = raw_dir()
        os.remove(os.path.join(self.raw, "ct.TerminateInstances.json"))
        self.assertEqual(self.run_main(SMOKE), 4)


if __name__ == "__main__":
    unittest.main()
