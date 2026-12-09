#!/usr/bin/env python3
"""P8 drift lab state logic (SPEC-P8 P8-T2 B, ADR-0010, DRF-93).

The bash scripts experiments/drift/mutate.sh and observe.sh only call AWS and
kubectl; every decision is made here so it can be unit tested offline.

Input is the JSON of `aws ec2 describe-security-group-rules` for the lab group.
Output never contains an AWS ID: rule IDs become aliases (declared-1, ...,
foreign-1, ...) in the order they are first seen, so the result can go into
evidence (SPEC-P8 P8-T1 C: alias, UTC time, action and outcome only).

Commands (stdin is JSON, stdout is JSON):
  classify   rules JSON [--aliases F]    -> state of one poll (F keeps aliases across polls)
  target     rules JSON, --mutation Mx   -> the rule ID to act on (mutate.sh only; never stored)
  foreign    rules JSON                  -> IDs of inbound rules that are not declared (undo only)
  params     (no stdin)                  -> "M1 port, M1 source, M3 source, declared port" for the CLI
  summarize  JSONL of polls, --mutation Mx --t0 T --stop S [--interval I]
                                         -> remediation result (t0 = mutation response)
                                            and the measured poll cadence
  result     --summary F --events F --logs F --stop S -> one evidence row with detection
  events     kubectl events JSON, --since T -> controller events of the lab objects
  loglines   provider log text, --since T  -> first detection/correction log lines
"""
import argparse
import datetime as dt
import json
import re
import sys

# The declared rule of gitops/drift-lab/lab/security-group.yaml (a unit test
# keeps them equal), the M1 foreign rule and the M3 changed source.
LAB_TAG = ("zero-drift.io/lab", "drift-sg")
DECLARED = {"protocol": "tcp", "from": 5432, "to": 5432, "cidr": "192.168.250.0/24"}
M1_RULE = {"protocol": "tcp", "from": 8443, "to": 8443, "cidr": "192.168.251.0/24"}
M3_CIDR = "192.168.252.0/24"
MUTATIONS = ("M1", "M2", "M3")


def _utc(s):
    return dt.datetime.fromisoformat(s.replace("Z", "+00:00")).astimezone(dt.timezone.utc)


def _iso(t):
    return t.strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"


def _spec(rule):
    return {"protocol": str(rule.get("IpProtocol")), "from": rule.get("FromPort"),
            "to": rule.get("ToPort"), "cidr": rule.get("CidrIpv4")}


def _tags(rule):
    return {t.get("Key"): t.get("Value") for t in rule.get("Tags") or []}


def is_declared(rule):
    """The declared rule: inbound, exactly the declared spec, with the lab tag."""
    return (not rule.get("IsEgress") and _spec(rule) == DECLARED
            and _tags(rule).get(LAB_TAG[0]) == LAB_TAG[1])


def classify(reply, aliases=None):
    """One poll. `aliases` maps real rule IDs to aliases across polls (kept by the caller)."""
    aliases = {} if aliases is None else aliases
    rules = reply.get("SecurityGroupRules") or []
    ingress = [r for r in rules if not r.get("IsEgress")]

    def alias(r, kind):
        rid = r.get("SecurityGroupRuleId") or f"?{len(aliases)}"
        if rid not in aliases:
            n = sum(1 for a in aliases.values() if a.startswith(kind)) + 1
            aliases[rid] = f"{kind}-{n}"
        return aliases[rid]

    declared = [alias(r, "declared") for r in ingress if is_declared(r)]
    foreign = [alias(r, "foreign") for r in ingress if not is_declared(r)]
    return {
        "declared_present": len(declared) == 1,
        "declared_aliases": declared,
        "foreign_count": len(foreign),
        "foreign_aliases": foreign,
        "m1_rule_present": any(_spec(r) == M1_RULE for r in ingress),
        "egress_count": len(rules) - len(ingress),
    }


def desired(state):
    """Desired state of the lab group: exactly the declared rule and nothing else inbound.
    Same test for M1 (foreign rule removed), M2 (rule back) and M3 (rule restored)."""
    return state["declared_present"] and state["foreign_count"] == 0


def target(reply, mutation):
    """Rule ID mutate.sh acts on. M1 adds a rule (no target). M2 revokes and M3 modifies
    the declared rule; it must exist exactly once, else the mutation is refused."""
    if mutation == "M1":
        return None
    found = [r for r in reply.get("SecurityGroupRules") or [] if is_declared(r)]
    if len(found) != 1:
        raise ValueError(f"expected one declared rule, found {len(found)}")
    return found[0]["SecurityGroupRuleId"]


def foreign_ids(reply):
    """Inbound rules that are not the declared rule (undo of M1/M3 leftovers; mutate.sh only)."""
    return [r["SecurityGroupRuleId"] for r in reply.get("SecurityGroupRules") or []
            if not r.get("IsEgress") and not is_declared(r)]


def params():
    """Values mutate.sh passes to the AWS CLI, from the constants above."""
    return f'{M1_RULE["from"]} {M1_RULE["cidr"]} {M3_CIDR} {DECLARED["from"]}'


def cadence(after, t0, interval_s=None):
    """Real poll cadence after t0, measured from the poll times (DRF-98: a nominal
    5 s loop ran at 7-8 s). first_poll_after_t0_s bounds how fast a correction
    can be and still be seen; a gap far above the nominal interval widens the
    measurement uncertainty that EXPERIMENT_PLAN §6 states as one interval."""
    times = [_utc(p["at_utc"]) for p in after]
    gaps = sorted((b - a).total_seconds() for a, b in zip(times, times[1:]))
    return {
        "poll_interval_nominal_s": interval_s,
        "first_poll_after_t0_s": round((times[0] - t0).total_seconds(), 3) if times else None,
        "poll_gap_median_s": round(gaps[(len(gaps) - 1) // 2], 3) if gaps else None,
        "poll_gap_max_s": round(gaps[-1], 3) if gaps else None,
    }


def summarize(polls, mutation, t0_utc, stop_s, interval_s=None):
    """Remediation result from the polls after t0.

    t0 is the time the mutation API returned success (EXPERIMENT_PLAN §6, H4:
    "AWS mutation API returns success"), i.e. response_utc of mutate.sh.

    end_utc: first poll in the desired state after the mutation took effect (a
    poll that was not desired must come first, so a poll taken before the change
    reached AWS is never counted as a correction). repeat_corrections: how many
    times the state left desired again after end_utc (a reconcile loop shows up
    here, as does a declared rule replaced more than once)."""
    t0 = _utc(t0_utc)
    every = sorted((p for p in polls if _utc(p["at_utc"]) >= t0), key=lambda p: p["at_utc"])
    # A failed read is not a state: it is counted, and any after t0 makes the trial READ_FAILED (review H8).
    failed_reads = [p for p in every if p.get("read_failed")]
    after = [p for p in every if not p.get("read_failed")]
    seen_change = False
    end = None
    for p in after:
        if not p["desired"]:
            seen_change = True
        elif seen_change:
            end = p
            break
    flips = 0
    if end is not None:
        state = True
        for p in after[after.index(end):]:
            if state and not p["desired"]:
                flips += 1
            state = p["desired"]
    declared_seen = sorted({a for p in after for a in p.get("declared_aliases", [])})
    res = {
        "mutation": mutation,
        "t0_utc": _iso(t0),
        "t0_source": "mutation_response",
        "polls": len(after),
        "mutation_seen": seen_change,
        "end_utc": end["at_utc"] if end else None,
        "duration_s": round((_utc(end["at_utc"]) - t0).total_seconds(), 3) if end else None,
        "repeat_corrections": flips,
        "declared_rule_aliases": declared_seen,
        "last_desired": bool(after and after[-1]["desired"]),
        "read_failures": len(failed_reads),
    }
    res.update(cadence(after, t0, interval_s))
    # Pilot 09/12, F5: the true end lies between the last drifted poll and end_utc. end_bracket_s is that window,
    # the measurement uncertainty of duration_s (one interval when the cadence holds).
    i = after.index(end) if end is not None else 0
    res["end_bracket_s"] = round((_utc(end["at_utc"]) - _utc(after[i - 1]["at_utc"])).total_seconds(), 3) if i > 0 else None
    if failed_reads:
        res["outcome"] = "READ_FAILED"
    elif not seen_change:
        res["outcome"] = "MUTATION_NOT_OBSERVED"
    elif end is None:
        res["outcome"] = "NOT_CORRECTED"
    elif end and res["duration_s"] > stop_s:
        res["outcome"] = "CORRECTED_AFTER_STOP"
    elif flips:
        res["outcome"] = "CORRECTED_THEN_DIVERGED"
    else:
        res["outcome"] = "CORRECTED"
    return res


def result(summary, events_list, logs, stop_s):
    """One evidence row: remediation summary plus the first detection signal after t0.
    Detection is the earliest controller event or provider log line about a lab
    object (EXPERIMENT_PLAN §6, H4 detection); none within the stop limit -> null."""
    t0 = _utc(summary["t0_utc"])
    cands = [(_utc(e["at_utc"]), f'event:{e["reason"]}') for e in events_list]
    cands += [(_utc(v), f"log:{k}") for k, v in logs.items() if k != "observed_up_to_date"]
    cands = sorted(c for c in cands if t0 <= c[0] and (c[0] - t0).total_seconds() <= stop_s)
    out = dict(summary)
    out["detection_utc"] = _iso(cands[0][0]) if cands else None
    out["detection_source"] = cands[0][1] if cands else None
    out["detection_s"] = round((cands[0][0] - t0).total_seconds(), 3) if cands else None
    out["events"] = events_list
    out["log_first_seen"] = logs
    return out


LAB_KINDS = {"SecurityGroup", "SecurityGroupIngressRule"}


def events(reply, since_utc):
    """Kubernetes events of the lab objects since the mutation: time, kind, alias, reason."""
    since = _utc(since_utc)
    out = []
    for e in reply.get("items") or []:
        obj = e.get("involvedObject") or e.get("regarding") or {}
        at = e.get("lastTimestamp") or e.get("eventTime") or (e.get("metadata") or {}).get("creationTimestamp")
        if obj.get("kind") not in LAB_KINDS or not at or _utc(at) < since:
            continue
        out.append({"at_utc": _iso(_utc(at)), "kind": obj.get("kind"), "object": obj.get("name"),
                    "type": e.get("type"), "reason": e.get("reason"), "count": e.get("count", 1)})
    return sorted(out, key=lambda x: x["at_utc"])


# Crossplane managed reconciler (crossplane-runtime) debug lines that can serve
# as detection or correction evidence. Only the pattern name and time are kept:
# the lines themselves can hold AWS IDs.
LOG_PATTERNS = {
    "observed_not_up_to_date": re.compile(r"External resource differs from desired state|is not up to date", re.I),
    "update_requested": re.compile(r"Successfully requested update of external resource", re.I),
    "create_requested": re.compile(r"Successfully requested creation of external resource", re.I),
    "observed_up_to_date": re.compile(r"External resource is up to date", re.I),
}
_TS = re.compile(r'"ts"\s*:\s*"?([0-9T:.\-+Z]+)"?|^(\d{4}-\d\d-\d\dT[0-9:.]+Z)')


def loglines(text, since_utc, lab_names=("drift-lab", "drift-lab-declared")):
    """First time each pattern appears for a lab object since the mutation."""
    since = _utc(since_utc)
    first = {}
    for line in text.splitlines():
        if not any(n in line for n in lab_names):
            continue
        m = _TS.search(line)
        if not m:
            continue
        try:
            at = _utc(m.group(1) or m.group(2))
        except ValueError:
            continue
        if at < since:
            continue
        for name, rx in LOG_PATTERNS.items():
            if rx.search(line) and (name not in first or at < first[name]):
                first[name] = at
    return {k: _iso(v) for k, v in sorted(first.items(), key=lambda kv: kv[1])}


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("command", choices=["classify", "target", "foreign", "params", "summarize", "events", "loglines", "result"])
    ap.add_argument("--mutation", choices=MUTATIONS)
    ap.add_argument("--t0", help="mutation response time (UTC)")
    ap.add_argument("--summary")
    ap.add_argument("--events")
    ap.add_argument("--logs")
    ap.add_argument("--since")
    ap.add_argument("--stop", type=float, default=600)
    ap.add_argument("--interval", type=float, help="nominal poll interval (s), recorded next to the measured cadence")
    ap.add_argument("--at")
    ap.add_argument("--aliases", help="JSON file mapping rule IDs to aliases across polls; keep it outside Git")
    a = ap.parse_args(argv)
    if a.command == "params":
        print(params())
        return 0
    if a.command == "result":
        loaded = []
        for f in (a.summary, a.events, a.logs):
            with open(f, encoding="utf-8") as fh:
                loaded.append(json.load(fh))
        print(json.dumps(result(*loaded, a.stop), indent=1, sort_keys=True))
        return 0
    raw = sys.stdin.read()
    try:
        if a.command == "classify":
            aliases = {}
            if a.aliases:
                try:
                    with open(a.aliases, encoding="utf-8") as f:
                        aliases = json.load(f)
                except FileNotFoundError:
                    pass
            st = classify(json.loads(raw), aliases)
            if a.aliases:
                with open(a.aliases, "w", encoding="utf-8") as f:
                    json.dump(aliases, f)
            st["desired"] = desired(st)
            if a.at:
                st = {"at_utc": a.at, **st}
            print(json.dumps(st, sort_keys=True))
        elif a.command == "target":
            rid = target(json.loads(raw), a.mutation)
            print(rid or "")
        elif a.command == "foreign":
            print(" ".join(foreign_ids(json.loads(raw))))
        elif a.command == "summarize":
            polls = [json.loads(x) for x in raw.splitlines() if x.strip()]
            print(json.dumps(summarize(polls, a.mutation, a.t0, a.stop, a.interval), indent=1, sort_keys=True))
        elif a.command == "events":
            print(json.dumps(events(json.loads(raw), a.since), indent=1))
        else:
            print(json.dumps(loglines(raw, a.since), indent=1, sort_keys=True))
    except (ValueError, KeyError, TypeError) as e:
        print(f"drift_state: {a.command}: {e}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
