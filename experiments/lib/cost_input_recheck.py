"""Re-check a committed cost_input.json against inputs read again from AWS (SPEC-P7 scenario 3).

For a run whose raw inputs were deleted without hashes (window P7-L3-20261202-01), the inputs are read
again, read only, from sources AWS still keeps, and every raw file is hashed:
  ct.RunInstances.json, ct.TerminateInstances.json   CloudTrail LookupEvents (90 days): launch, type, zone,
                                                     Spot or On-Demand, role tags, root volume; termination time
  ct.CreateLaunchTemplate.json (optional)            root volume of a launch from a launch template (Karpenter)
  spot.<type>.<zone>.json                            EC2 DescribeSpotPriceHistory, same range as the collector
  od.<type>.json                                     AWS Price List get-products, same filters as the collector
  ebs.gp3.json                                       AWS Price List get-products, gp3 storage in the region
  collected_at.txt                                   UTC time the reads started

Every instance and every price in cost_input.json must be found again, equal. Prints JSON with the raw file
hashes and one verdict per check; no instance ids, no account values. Exit 0 MATCH, 1 MISMATCH, 4 missing input.

CLI: python -I cost_input_recheck.py RAW_DIR COST_INPUT [COST_INPUT ...]
"""
import datetime as dt
import glob
import hashlib
import json
import os
import sys
from decimal import Decimal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from timeline_normalize import on_demand_price, utc  # noqa: E402  same parsing as the collector


class Refused(Exception):
    pass


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 16), b""):
            h.update(chunk)
    return h.hexdigest()


def events(raw, name):
    p = os.path.join(raw, f"ct.{name}.json")
    if not os.path.isfile(p):
        raise Refused(f"missing ct.{name}.json")
    with open(p, encoding="utf-8") as f:
        return [json.loads(e["CloudTrailEvent"]) for e in json.load(f).get("Events", [])]


def role(tags):
    if tags.get("zero-drift.io/role") == "baseline":
        return "baseline"
    if "karpenter.sh/nodepool" in tags:
        return "batch"
    if "eks:nodegroup-name" in tags:
        return "system"
    return "other"


def gp3_gb(mappings):
    """Size of the gp3 volumes in a block device mapping, in either CloudTrail spelling; None if none."""
    total = None
    for m in mappings or []:
        ebs = m.get("ebs") or m.get("Ebs") or {}
        if (ebs.get("volumeType") or ebs.get("VolumeType")) == "gp3":
            total = (total or 0) + int(ebs.get("volumeSize") or ebs.get("VolumeSize") or 0)
    return total


def launch_template_volumes(raw):
    p = os.path.join(raw, "ct.CreateLaunchTemplate.json")
    if not os.path.isfile(p):
        return {}
    out = {}
    for c in events(raw, "CreateLaunchTemplate"):
        if c.get("errorCode"):
            continue
        rq = (c.get("requestParameters") or {}).get("CreateLaunchTemplateRequest") or {}
        lt = ((c.get("responseElements") or {}).get("CreateLaunchTemplateResponse") or {}).get("launchTemplate") or {}
        bdm = (rq.get("LaunchTemplateData") or {}).get("BlockDeviceMapping")
        bdm = bdm if isinstance(bdm, list) else [bdm] if bdm else []
        for k in ("launchTemplateId", "launchTemplateName"):
            if lt.get(k):
                out[lt[k]] = gp3_gb(bdm)
    return out


def instances(raw):
    """Launched instances from successful RunInstances events (EC2 Fleet launches appear there too, called
    by ec2fleet.amazonaws.com), with the time of the TerminateInstances call that ended them."""
    ended = {}
    for c in events(raw, "TerminateInstances"):
        if c.get("errorCode"):
            continue
        for it in ((c.get("responseElements") or {}).get("instancesSet") or {}).get("items", []):
            ended.setdefault(it["instanceId"], utc(c["eventTime"]))
    lt_gb = launch_template_volumes(raw)
    out = []
    for c in events(raw, "RunInstances"):
        if c.get("errorCode"):
            continue
        rq = c.get("requestParameters") or {}
        tags = {t["key"]: t["value"] for s in (rq.get("tagSpecificationSet") or {}).get("items", [])
                for t in s.get("tags", [])}
        gb = gp3_gb((rq.get("blockDeviceMapping") or {}).get("items"))
        if gb is None:
            ref = rq.get("launchTemplate") or {}
            gb = lt_gb.get(ref.get("launchTemplateId")) or lt_gb.get(ref.get("launchTemplateName"))
        for it in ((c.get("responseElements") or {}).get("instancesSet") or {}).get("items", []):
            lt = it.get("launchTime")
            launch = (dt.datetime.fromtimestamp(lt / 1000, dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
                      if isinstance(lt, (int, float)) else utc(lt or c["eventTime"]))
            out.append({"role": role(tags), "instance_type": it.get("instanceType"),
                        "capacity_type": "spot" if it.get("instanceLifecycle") == "spot" else "on-demand",
                        "zone": (it.get("placement") or {}).get("availabilityZone"),
                        "launch_utc": launch, "termination_utc": ended.get(it["instanceId"]),
                        "volume_gb": str(gb) if gb is not None else None})
    return out


def prices(raw):
    spot, od = [], {}
    for p in sorted(glob.glob(os.path.join(raw, "spot.*.json"))):
        with open(p, encoding="utf-8") as f:
            for h in json.load(f).get("SpotPriceHistory", []):
                spot.append({"instance_type": h["InstanceType"], "zone": h["AvailabilityZone"],
                             "from_utc": utc(h["Timestamp"]), "usd_per_hour": h["SpotPrice"]})
    for p in sorted(glob.glob(os.path.join(raw, "od.*.json"))):
        itype = os.path.basename(p)[3:-5]
        with open(p, encoding="utf-8") as f:
            usd = on_demand_price(json.load(f))
        if usd:
            od[itype] = usd
    gp3 = None
    p = os.path.join(raw, "ebs.gp3.json")
    if os.path.isfile(p):
        with open(p, encoding="utf-8") as f:
            for item in json.load(f).get("PriceList", []):
                item = json.loads(item) if isinstance(item, str) else item
                if item.get("product", {}).get("attributes", {}).get("usagetype", "").endswith("EBS:VolumeUsage.gp3"):
                    for term in item.get("terms", {}).get("OnDemand", {}).values():
                        for dim in term.get("priceDimensions", {}).values():
                            if dim.get("unit") == "GB-Mo":
                                gp3 = dim.get("pricePerUnit", {}).get("USD")
    return sorted(spot, key=lambda h: (h["instance_type"], h["zone"], h["from_utc"])), od, gp3


KEYS = ("instance_type", "capacity_type", "zone", "launch_utc", "termination_utc", "volume_gb")


def shown(path):
    """Path as it is shown in the output: relative to the working directory when it can be."""
    try:
        return os.path.relpath(path).replace(os.sep, "/")
    except ValueError:  # another drive on Windows
        return os.path.basename(path)


def recheck(raw, cost_inputs):
    files = sorted(f for f in os.listdir(raw) if os.path.isfile(os.path.join(raw, f)))
    if "collected_at.txt" not in files:
        raise Refused("missing collected_at.txt")
    with open(os.path.join(raw, "collected_at.txt"), encoding="utf-8") as f:
        collected_at = f.read().strip()
    found = instances(raw)
    spot, od, gp3 = prices(raw)
    runs, ok = [], True
    for path in cost_inputs:
        with open(path, encoding="utf-8") as f:
            ci = json.load(f)
        checks = []
        for x in ci.get("instances", []):
            # the alias carries the role (batch-1, baseline-1): the instance found again must have that role
            same = [y for y in found if all(y[k] == x.get(k) for k in KEYS)
                    and y["role"] == str(x.get("alias", "")).rsplit("-", 1)[0]]
            checks.append({"what": f"instance {x.get('alias')}", "match": len(same) == 1,
                           "detail": {k: x.get(k) for k in KEYS} | {"found_again": len(same)}})
        for itype, p in ci.get("prices", {}).get("on_demand", {}).items():
            checks.append({"what": f"on-demand {itype}", "match": od.get(itype) == p.get("usd_per_hour"),
                           "detail": {"committed": p.get("usd_per_hour"), "found_again": od.get(itype)}})
        if any(x.get("volume_gb") not in (None, "0", 0) for x in ci.get("instances", [])):
            committed = ci.get("prices", {}).get("ebs_gp3_usd_per_gb_month")
            checks.append({"what": "ebs gp3 price",
                           "match": gp3 is not None and committed is not None and Decimal(gp3) == Decimal(str(committed)),
                           "detail": {"committed": committed, "found_again": gp3}})
        want = sorted(ci.get("prices", {}).get("spot", []), key=lambda h: (h["instance_type"], h["zone"], h["from_utc"]))
        if want or any(x.get("capacity_type") == "spot" for x in ci.get("instances", [])):
            checks.append({"what": "spot history", "match": bool(want) and want == spot,
                           "detail": {"committed_records": len(want), "found_again": len(spot)}})
        run_ok = bool(checks) and all(c["match"] for c in checks)
        ok &= run_ok
        runs.append({"run_id": ci.get("run_id"), "cost_input": shown(path),
                     "cost_input_sha256": sha256(path), "result": "MATCH" if run_ok else "MISMATCH",
                     "checks": checks})
    return {"collected_at_utc": collected_at,
            "raw_sha256": {f: sha256(os.path.join(raw, f)) for f in files},
            "sources": {"ct.RunInstances.json": "CloudTrail LookupEvents RunInstances",
                        "ct.CreateLaunchTemplate.json": "CloudTrail LookupEvents CreateLaunchTemplate",
                        "ebs.gp3.json": "AWS Price List (get-products), gp3 storage",
                        "other files": "read in the same session, hashed, not used by a check",
                        "ct.TerminateInstances.json": "CloudTrail LookupEvents TerminateInstances",
                        "spot.*.json": "EC2 DescribeSpotPriceHistory", "od.*.json": "AWS Price List (get-products)"},
            "runs": runs, "result": "MATCH" if ok else "MISMATCH"}


def main(argv=None):
    argv = list(sys.argv[1:] if argv is None else argv)
    if len(argv) < 2:
        print(__doc__.split("CLI:")[1], file=sys.stderr)
        return 2
    try:
        out = recheck(argv[0], argv[1:])
    except (Refused, OSError, ValueError, KeyError) as e:
        print(f"cost_input_recheck: REFUSED: {e.__class__.__name__} {e}", file=sys.stderr)
        return 4
    print(json.dumps(out, indent=1, sort_keys=True))
    return 0 if out["result"] == "MATCH" else 1


if __name__ == "__main__":
    sys.exit(main())
