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

The committed input must be complete first (instances, valid times, every price the cost needs), else exit 4.
Every instance and every price in cost_input.json must then be found again, equal: the role comes from the
instance's own tags, the volume is the root device only (any other EBS volume is a mismatch), and an instance
found again matches one committed instance only. Prints JSON with the raw file hashes and one verdict per
check; no instance ids, no account values. Exit 0 MATCH, 1 MISMATCH, 4 missing or incomplete input.

CLI: python -I cost_input_recheck.py RAW_DIR COST_INPUT [COST_INPUT ...]
"""
import datetime as dt
import glob
import hashlib
import json
import os
import re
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


def ebs_mappings(mappings):
    """(device name, volume type, GB) of every EBS mapping, in either CloudTrail spelling."""
    out = []
    for m in mappings or []:
        ebs = m.get("ebs") or m.get("Ebs")
        if ebs:
            out.append((m.get("deviceName") or m.get("DeviceName"), ebs.get("volumeType") or ebs.get("VolumeType"),
                        ebs.get("volumeSize") or ebs.get("VolumeSize")))
    return out


def root_gp3(mappings, root_device):
    """(root gp3 GB as a string or None, number of other EBS volumes). The cost contract counts only the root
    volume (Codex on #124): the root is chosen by device name, never by adding volumes up, and any other EBS
    volume is reported so that it cannot pass as part of the root."""
    root = [m for m in mappings if m[0] == root_device]
    others = len(mappings) - len(root)
    if len(root) != 1 or root[0][1] != "gp3" or not isinstance(root[0][2], int):
        return None, others
    return str(root[0][2]), others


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
                out[lt[k]] = (str(lt.get("latestVersionNumber", 1)), ebs_mappings(bdm))
    return out


def launch_mappings(rq, templates):
    """EBS mappings an instance really got: the launch template's mappings, overridden device by device by the
    mappings in the request, as EC2 does (Codex on #124: a request mapping must not hide a template volume).
    None when the request names a template, or a template version, that is not in the CloudTrail data."""
    merged = {}
    ref = rq.get("launchTemplate") or {}
    if ref:
        t = templates.get(ref.get("launchTemplateId")) or templates.get(ref.get("launchTemplateName"))
        if t is None or str(ref.get("version")) != t[0]:  # $Latest, $Default or a later version: not known
            return None
        merged.update({m[0]: m for m in t[1]})
    merged.update({m[0]: m for m in ebs_mappings((rq.get("blockDeviceMapping") or {}).get("items"))})
    return list(merged.values())


def instances(raw):
    """Launched instances from successful RunInstances events (EC2 Fleet launches appear there too, called
    by ec2fleet.amazonaws.com), with the time of the TerminateInstances call that ended them. One record per
    instance id (Codex on #124: an idempotent retry returns the same instance again); a record that differs
    between two events of the same id is marked as a conflict and matches nothing. The id stays internal."""
    ended = {}
    for c in events(raw, "TerminateInstances"):
        if c.get("errorCode"):
            continue
        for it in ((c.get("responseElements") or {}).get("instancesSet") or {}).get("items", []):
            ended.setdefault(it["instanceId"], utc(c["eventTime"]))
    templates = launch_template_volumes(raw)
    out = {}
    for c in events(raw, "RunInstances"):
        if c.get("errorCode"):
            continue
        rq = c.get("requestParameters") or {}
        # role from the tags of the instance only, never from tags meant for its volumes (Codex on #124)
        tags = {t["key"]: t["value"] for s in (rq.get("tagSpecificationSet") or {}).get("items", [])
                if s.get("resourceType") == "instance" for t in s.get("tags", [])}
        maps = launch_mappings(rq, templates)
        for it in ((c.get("responseElements") or {}).get("instancesSet") or {}).get("items", []):
            lt = it.get("launchTime")
            launch = (dt.datetime.fromtimestamp(lt / 1000, dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
                      if isinstance(lt, (int, float)) else utc(lt or c["eventTime"]))
            gb, others = root_gp3(maps, it.get("rootDeviceName")) if maps is not None else (None, 0)
            rec = {"role": role(tags), "instance_type": it.get("instanceType"),
                   "capacity_type": "spot" if it.get("instanceLifecycle") == "spot" else "on-demand",
                   "zone": (it.get("placement") or {}).get("availabilityZone"),
                   "launch_utc": launch, "termination_utc": ended.get(it["instanceId"]),
                   "volume_gb": gb, "other_ebs_volumes": others, "conflict": False}
            old = out.get(it["instanceId"])
            if old is not None and old != rec:
                old["conflict"] = True
            elif old is None:
                out[it["instanceId"]] = rec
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


RFC = re.compile(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$")
ALIAS = re.compile(r"^(batch|baseline|system)-[1-9][0-9]*$")


def when(value, what):
    if not isinstance(value, str) or not RFC.match(value):
        raise Refused(f"{what}: not an RFC3339 UTC time")
    return dt.datetime.fromisoformat(value.replace("Z", "+00:00"))


def price(value, what):
    """A declared price must be a finite number, given as a string (as AWS gives it) or a number."""
    try:
        d = Decimal(str(value)) if isinstance(value, (str, int, float)) and not isinstance(value, bool) else None
    except ArithmeticError:
        d = None
    if d is None or not d.is_finite() or d < 0:
        raise Refused(f"{what}: not a price")
    return d


def validate(ci, name):
    """Everything the cost needs must be in the committed input before comparing: a missing or empty input
    is refused (exit 4), never compared into a MATCH (Codex on #124)."""
    xs = ci.get("instances")
    if not isinstance(xs, list) or not xs:
        raise Refused(f"{name}: no instances")
    aliases = [x.get("alias") for x in xs]
    if len(set(aliases)) != len(aliases):
        raise Refused(f"{name}: duplicate alias")
    pr = ci.get("prices") or {}
    # every price row that is declared must hold a price, used by an instance or not (Codex on #124)
    if not isinstance(pr.get("on_demand") or {}, dict) or not isinstance(pr.get("spot") or [], list):
        raise Refused(f"{name}: prices are malformed")
    for itype, row in (pr.get("on_demand") or {}).items():
        price((row or {}).get("usd_per_hour") if isinstance(row, dict) else None, f"{name}: on-demand {itype}")
    for h in pr.get("spot") or []:
        h = h if isinstance(h, dict) else {}
        if not h.get("instance_type") or not h.get("zone"):
            raise Refused(f"{name}: a Spot price row has no type or zone")
        when(h.get("from_utc"), f"{name}: Spot price row")
        price(h.get("usd_per_hour"), f"{name}: Spot {h.get('instance_type')} {h.get('zone')}")
    if pr.get("ebs_gp3_usd_per_gb_month") is not None:
        price(pr["ebs_gp3_usd_per_gb_month"], f"{name}: gp3")
    for x in xs:
        a = x.get("alias")
        if not isinstance(a, str) or not ALIAS.match(a):
            raise Refused(f"{name}: alias {a!r} does not name a role")
        for k in ("instance_type", "zone"):
            if not isinstance(x.get(k), str) or not x[k]:
                raise Refused(f"{name}: {a} has no {k}")
        if x.get("capacity_type") not in ("spot", "on-demand"):
            raise Refused(f"{name}: {a} capacity_type is not spot or on-demand")
        if when(x.get("termination_utc"), f"{name}: {a} termination") <= when(x.get("launch_utc"), f"{name}: {a} launch"):
            raise Refused(f"{name}: {a} ends before it starts")
        if not isinstance(x.get("volume_gb"), str) or not x["volume_gb"].isdigit():
            raise Refused(f"{name}: {a} has no volume_gb")
        if not ((pr.get("on_demand") or {}).get(x["instance_type"]) or {}).get("usd_per_hour"):
            raise Refused(f"{name}: no On-Demand price for {x['instance_type']}")
        if x["capacity_type"] == "spot" and not [h for h in pr.get("spot") or []
                                                 if (h.get("instance_type"), h.get("zone")) == (x["instance_type"], x["zone"])]:
            raise Refused(f"{name}: {a} is Spot and has no Spot price")
        if int(x["volume_gb"]) > 0 and pr.get("ebs_gp3_usd_per_gb_month") in (None, ""):
            raise Refused(f"{name}: no gp3 price")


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
    when(collected_at, "collected_at.txt")
    found = instances(raw)
    spot, od, gp3 = prices(raw)
    docs = []
    for path in cost_inputs:
        with open(path, encoding="utf-8") as f:
            ci = json.load(f)
        validate(ci, shown(path))
        docs.append((path, ci))
    used = set()  # instance ids: one instance found again matches one committed instance, across all runs
    runs, ok = [], True
    for path, ci in docs:
        checks = []
        for x in ci["instances"]:
            # the alias carries the role (batch-1, baseline-1): the instance found again must have that role
            same = [i for i, y in found.items() if all(y[k] == x.get(k) for k in KEYS) and not y["conflict"]
                    and y["role"] == x["alias"].rsplit("-", 1)[0] and y["other_ebs_volumes"] == 0]
            free = [i for i in same if i not in used]
            if free:
                used.add(free[0])
            checks.append({"what": f"instance {x['alias']}", "match": bool(free),
                           "detail": {k: x.get(k) for k in KEYS} | {"found_again": len(same),
                                                                    "already_matched": len(same) - len(free)}})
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
