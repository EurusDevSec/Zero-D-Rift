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
BASE_TAGS = {"zero-drift.io/role": "baseline"}


def ct(name, time, rq=None, rs=None, error=None):
    c = {"eventName": name, "eventTime": time, "requestParameters": rq, "responseElements": rs}
    if error:
        c["errorCode"] = error
    return {"CloudTrailEvent": json.dumps(c)}


def run_event(time, iid, lifecycle, zone, tags, bdm=None, lt=None, volume_tags=None):
    """bdm: root GB, or a list of (device, GB) mappings."""
    spec = [{"resourceType": "instance", "tags": [{"key": k, "value": v} for k, v in tags.items()]}]
    if volume_tags:
        spec.append({"resourceType": "volume", "tags": [{"key": k, "value": v} for k, v in volume_tags.items()]})
    rq = {"tagSpecificationSet": {"items": spec}}
    if bdm:
        maps = [("/dev/xvda", bdm)] if isinstance(bdm, int) else bdm
        rq["blockDeviceMapping"] = {"items": [{"deviceName": d, "ebs": {"volumeSize": gb, "volumeType": "gp3"}}
                                              for d, gb in maps]}
    if lt:
        rq["launchTemplate"] = {"launchTemplateId": lt[0], "version": lt[1]} if isinstance(lt, tuple) else \
            {"launchTemplateId": lt, "version": "1"}
    item = {"instanceId": iid, "instanceType": "m5.large", "placement": {"availabilityZone": zone},
            "rootDeviceName": "/dev/xvda"}
    if lifecycle:
        item["instanceLifecycle"] = lifecycle
    return ct("RunInstances", time, rq, {"instancesSet": {"items": [item]}})


def base_event(**kw):
    args = {"tags": BASE_TAGS, "bdm": 20} | kw
    return run_event("2026-01-01T02:00:00Z", OD_ID, None, "us-east-1b", **args)


def od_products(usd, unit="Hrs", usagetype=None):
    item = {"product": {"attributes": {"usagetype": usagetype or "BoxUsage:m5.large"}},
            "terms": {"OnDemand": {"t": {"priceDimensions": {"d": {"unit": unit, "pricePerUnit": {"USD": usd}}}}}}}
    return {"PriceList": [json.dumps(item)]}


SPOT = [{"InstanceType": "m5.large", "AvailabilityZone": "us-east-1a", "Timestamp": "2026-01-01T00:00:00+00:00",
         "SpotPrice": "0.043200"}]


def raw_dir(base=None, terminate_base=True, extra_runs=(), template_maps=None):
    """base replaces the baseline RunInstances event; extra_runs are added RunInstances events;
    template_maps: (device, GB) mappings of the launch template (default: root 20 GB)."""
    maps = template_maps or [("/dev/xvda", 20)]
    tmpl = [{"Ebs": {"VolumeType": "gp3", "VolumeSize": gb}, "DeviceName": dev} for dev, gb in maps]
    d = tempfile.mkdtemp()
    ends = [ct("TerminateInstances", "2026-01-01T01:07:00Z", {}, {"instancesSet": {"items": [{"instanceId": SPOT_ID}]}})]
    if terminate_base:
        ends.append(ct("TerminateInstances", "2026-01-01T03:00:00Z", {},
                       {"instancesSet": {"items": [{"instanceId": OD_ID}]}}))
    files = {
        "collected_at.txt": "2026-01-01T12:00:00Z\n",
        "ct.RunInstances.json": {"Events": [
            run_event("2026-01-01T01:00:00Z", SPOT_ID, "spot", "us-east-1a", {"karpenter.sh/nodepool": "batch-spot"},
                      lt=LT_ID),
            base or base_event(), *extra_runs,
            ct("RunInstances", "2026-01-01T01:30:00Z", {}, None, error="Client.DryRunOperation")]},
        "ct.TerminateInstances.json": {"Events": ends},
        "ct.CreateLaunchTemplate.json": {"Events": [ct(
            "CreateLaunchTemplate", "2026-01-01T00:59:57Z",
            {"CreateLaunchTemplateRequest": {"LaunchTemplateData": {
                "BlockDeviceMapping": tmpl[0] if len(tmpl) == 1 else tmpl}}},
            {"CreateLaunchTemplateResponse": {"launchTemplate": {"launchTemplateId": LT_ID, "latestVersionNumber": 1}}})]},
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


def edit(doc, change):
    doc = copy.deepcopy(doc)
    change(doc)
    return doc


class Recheck(unittest.TestCase):
    def setUp(self):
        self.raws, self.out = [], tempfile.mkdtemp()
        self.raw = self.new_raw()

    def tearDown(self):
        for d in self.raws + [self.out]:
            shutil.rmtree(d, ignore_errors=True)

    def new_raw(self, **kw):
        self.raws.append(raw_dir(**kw))
        return self.raws[-1]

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
        cases = [edit(SMOKE, lambda d, k=k, v=v: d["instances"][0].update({k: v}))
                 for k, v in (("termination_utc", "2026-01-01T01:08:00Z"), ("volume_gb", "30"),
                              ("capacity_type", "on-demand"))]
        cases += [edit(SMOKE, lambda d: d["prices"]["spot"][0].update(usd_per_hour="0.040000")),
                  edit(SMOKE, lambda d: d["prices"]["on_demand"]["m5.large"].update(usd_per_hour="0.1")),
                  edit(SMOKE, lambda d: d["prices"].update(ebs_gp3_usd_per_gb_month="0.1")),
                  edit(BASE, lambda d: d["instances"][0].update(alias="batch-1"))]  # role differs from the tags
        for doc in cases:
            self.assertEqual(self.run_main(doc), 1, doc["instances"][0])

    def test_missing_raw_input_is_refused(self):
        os.remove(os.path.join(self.raw, "collected_at.txt"))
        self.assertEqual(self.run_main(SMOKE), 4)
        for body in ("", "yesterday\n"):  # Codex on #124: an empty collection time was accepted
            self.raw = self.new_raw()
            with open(os.path.join(self.raw, "collected_at.txt"), "w", encoding="utf-8") as f:
                f.write(body)
            self.assertEqual(self.run_main(SMOKE), 4, repr(body))
        self.raw = self.new_raw()
        os.remove(os.path.join(self.raw, "ct.TerminateInstances.json"))
        self.assertEqual(self.run_main(SMOKE), 4)

    def test_incomplete_committed_input_is_refused_not_matched(self):
        # Codex on #124: missing or empty instances, a missing On-Demand price and a missing termination gave rc=0.
        cases = [
            edit(BASE, lambda d: d.pop("instances")),
            edit(BASE, lambda d: d.update(instances=[])),
            edit(BASE, lambda d: d["prices"].update(on_demand={})),
            edit(BASE, lambda d: d["instances"][0].update(termination_utc=None)),
            edit(BASE, lambda d: d["instances"][0].update(launch_utc="2026-01-01 02:00")),
            edit(BASE, lambda d: d["instances"][0].update(termination_utc="2026-01-01T01:00:00Z")),
            edit(BASE, lambda d: d["instances"][0].pop("zone")),
            edit(BASE, lambda d: d["instances"][0].pop("volume_gb")),
            edit(BASE, lambda d: d["instances"][0].update(alias="node-1")),
            edit(BASE, lambda d: d["prices"].pop("ebs_gp3_usd_per_gb_month")),
            edit(BASE, lambda d: d["instances"].append(dict(d["instances"][0]))),  # duplicate alias
            edit(SMOKE, lambda d: d["prices"].update(spot=[])),
            edit(SMOKE, lambda d: d["instances"][0].update(zone="us-east-1b")),  # no Spot price for that zone
        ]
        for doc in cases:
            self.assertEqual(self.run_main(doc), 4, doc.get("instances"))

    def test_an_instance_found_again_matches_once(self):
        # Codex on #124: the same instance under two aliases, in one run or across two runs.
        twin = edit(BASE, lambda d: d["instances"].append(dict(d["instances"][0], alias="baseline-2")))
        self.assertEqual(self.run_main(twin), 1)
        self.assertEqual(self.run_main(BASE, BASE), 1)

    def test_an_instance_never_terminated_does_not_match(self):
        self.raw = self.new_raw(terminate_base=False)
        self.assertEqual(self.run_main(BASE), 1)

    def test_role_comes_from_instance_tags_not_volume_tags(self):
        # Codex on #124: instance tagged batch, its volume tagged baseline, committed as baseline.
        self.raw = self.new_raw(base=base_event(tags={"karpenter.sh/nodepool": "batch-od"}, volume_tags=BASE_TAGS))
        self.assertEqual(self.run_main(BASE), 1)

    def test_only_the_root_volume_counts(self):
        # Codex on #124: root 10 GB + data 10 GB must not pass as a 20 GB root; nor a 20 GB root plus a data
        # volume; nor a volume that is not the root device.
        for maps in ([("/dev/xvda", 10), ("/dev/xvdb", 10)], [("/dev/xvda", 20), ("/dev/xvdb", 10)],
                     [("/dev/xvdb", 20)]):
            self.raw = self.new_raw(base=base_event(bdm=maps))
            self.assertEqual(self.run_main(BASE), 1, maps)
        self.raw = self.new_raw(base=base_event(bdm=[("/dev/xvda", 20)]))
        self.assertEqual(self.run_main(BASE), 0)

    def test_same_instance_id_in_two_events_matches_once(self):
        # Codex round 2 on #124: an idempotent retry logs the same instance id twice.
        self.raw = self.new_raw(extra_runs=[base_event()])
        twin = edit(BASE, lambda d: d["instances"].append(dict(d["instances"][0], alias="baseline-2")))
        self.assertEqual(self.run_main(twin), 1)
        self.assertEqual(self.run_main(BASE, BASE), 1)
        self.assertEqual(self.run_main(BASE), 0)  # the one instance still matches once
        # two events of one id that disagree: the instance matches nothing
        self.raw = self.new_raw(extra_runs=[base_event(bdm=30)])
        self.assertEqual(self.run_main(BASE), 1)

    def test_request_mapping_does_not_hide_a_template_volume(self):
        # Codex round 2 on #124: template root 20 GB + data 10 GB, request overrides only the root.
        spot_with = lambda **kw: run_event("2026-01-01T01:00:00Z", SPOT_ID, "spot", "us-east-1a",  # noqa: E731
                                           {"karpenter.sh/nodepool": "batch-spot"}, **kw)
        self.raw = self.new_raw(template_maps=[("/dev/xvda", 20), ("/dev/xvdb", 10)])
        self.assertEqual(self.run_main(SMOKE), 1)
        raw = self.new_raw(template_maps=[("/dev/xvda", 20), ("/dev/xvdb", 10)])
        p = os.path.join(raw, "ct.RunInstances.json")
        with open(p, encoding="utf-8") as f:
            doc = json.load(f)
        doc["Events"][0] = spot_with(lt=LT_ID, bdm=20)
        with open(p, "w", encoding="utf-8") as f:
            json.dump(doc, f)
        self.raw = raw
        self.assertEqual(self.run_main(SMOKE), 1)
        # a request that overrides the root of a root-only template still matches
        raw = self.new_raw()
        doc["Events"][0] = spot_with(lt=LT_ID, bdm=20)
        with open(os.path.join(raw, "ct.RunInstances.json"), "w", encoding="utf-8") as f:
            json.dump(doc, f)
        self.raw = raw
        self.assertEqual(self.run_main(SMOKE), 0)

    def test_unknown_template_version_does_not_match(self):
        for version in ("$Latest", "$Default", "2"):
            raw = self.new_raw()
            p = os.path.join(raw, "ct.RunInstances.json")
            with open(p, encoding="utf-8") as f:
                doc = json.load(f)
            doc["Events"][0] = run_event("2026-01-01T01:00:00Z", SPOT_ID, "spot", "us-east-1a",
                                         {"karpenter.sh/nodepool": "batch-spot"}, lt=(LT_ID, version))
            with open(p, "w", encoding="utf-8") as f:
                json.dump(doc, f)
            self.raw = raw
            self.assertEqual(self.run_main(SMOKE), 1, version)

    def test_every_declared_price_row_must_hold_a_price(self):
        # Codex round 2 on #124 (LOW): an unused, empty On-Demand row gave rc=0.
        cases = [
            edit(SMOKE, lambda d: d["prices"]["on_demand"].update({"m6i.large": {}})),
            edit(SMOKE, lambda d: d["prices"]["on_demand"].update({"m6i.large": {"usd_per_hour": "NaN"}})),
            edit(SMOKE, lambda d: d["prices"]["on_demand"].update({"m6i.large": None})),
            edit(SMOKE, lambda d: d["prices"]["spot"].append({"instance_type": "m5.large", "zone": "us-east-1a",
                                                              "from_utc": "2026-01-01T00:30:00Z", "usd_per_hour": ""})),
            edit(SMOKE, lambda d: d["prices"]["spot"].append({"instance_type": "m5.large", "zone": "us-east-1a",
                                                              "from_utc": "soon", "usd_per_hour": "0.04"})),
            edit(SMOKE, lambda d: d["prices"].update(ebs_gp3_usd_per_gb_month="abc")),
            edit(SMOKE, lambda d: d["prices"].update(ebs_gp3_usd_per_gb_month=True)),
        ]
        for doc in cases:
            self.assertEqual(self.run_main(doc), 4, doc["prices"])


if __name__ == "__main__":
    unittest.main()
