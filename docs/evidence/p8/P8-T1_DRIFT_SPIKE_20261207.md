# P8-T1 C: drift spike on EKS (window P8-L3-20261207-01, DRF-92)

Status: **DONE**. Each of M1, M2, M3 applied once to the lab Security Group; the owner then approved EXPERIMENT_PLAN 0.3.0
items (a)–(b) at 05:00:13Z, verbatim: "Duyệt M3, poll 60 s" (H4 = M3, `--poll` 60 s; ADR-0010 option A, commit `c5ebd53`).

Setup: one lab group, one declared inbound rule (tcp 5432 from 192.168.250.0/24, a private RFC 1918 range not used by the VPC),
`provider-aws-ec2` at the pinned version with `--poll=1m`. Mutations by `experiments/drift/mutate.sh` as the injector role;
`observe.sh` polled AWS until the declared state returned, then watched for repeat corrections. Raw polls, events and
CloudTrail JSON stay outside Git; this file holds only aliases, UTC times, actions and outcomes.

## Owner prediction (before the window)

Recorded 2026-12-05T03:04:00Z, before any AWS resource existed, to "Will the system correct it by itself?":
M1 yes, M2 yes, M3 yes.

## Results

| Mutation | t0 (mutation response, UTC) | Outcome | Time to correction | Detection signal (time after t0) | Rule ID after | Repeat corrections |
|---|---|---|---|---|---|---|
| M1 add a foreign rule (tcp 8443) | 04:28:54.7 | **NOT_CORRECTED** (watched about 15 min, 114 polls) | n/a | none | n/a (foreign rule removed by `mutate.sh undo` at 04:44:20) | 0 |
| M2 revoke the declared rule | 04:46:57.8 | CORRECTED | 18.2 s | event `CreatedExternalResource` (10.2 s) | **new** ID (rule recreated) | 0 |
| M3 change the declared rule's source to 192.168.252.0/24 | 04:52:47.1 | CORRECTED | 27.1 s | event `UpdatedExternalResource` (18.9 s) | **same** ID (updated in place) | 0 |

Prediction vs result: M2 and M3 as predicted; **M1 was predicted wrong**. The provider owns only the rules it declared
(one `SecurityGroupIngressRule` object per rule). A rule added outside Git has no object, so nothing reconciles it. This is
the ownership limit recorded in ADR-0010 and EXPERIMENT_PLAN 0.3.0 §15.1 (a); M1 is reported as a limitation, not as H4.

## CloudTrail (lookups of the four Security Group event names, read 05:02Z)

| UTC | Call | Caller role | Meaning |
|---|---|---|---|
| 04:28:10 | CreateSecurityGroup | `zero-drift-p8-crossplane-ec2` | lab group created |
| 04:28:12 | AuthorizeSecurityGroupIngress | crossplane-ec2 | declared rule created |
| 04:28:51 | AuthorizeSecurityGroupIngress | `zero-drift-p8-drift-injector` | M1 |
| 04:44:20 | RevokeSecurityGroupIngress | drift-injector | `undo` of the M1 foreign rule |
| 04:46:54 | RevokeSecurityGroupIngress | drift-injector | M2 |
| 04:47:09 | AuthorizeSecurityGroupIngress | crossplane-ec2 | M2 correction (rule recreated) |
| 04:52:44 | ModifySecurityGroupRules | drift-injector | M3 |
| 04:53:06 | ModifySecurityGroupRules | crossplane-ec2 | M3 correction (in place) |

The lookups returned these eight calls and no others. Every mutation came from the injector role and every correction
from the provider role. The declared rule was revoked exactly once (04:46:54, M2): the
owner asked whether the rule had disappeared earlier; the poll timeline, the rule-ID comparison and this table show one
deletion only.

## Why M3 (selection rule: ownership, not speed)

M2 and M3 are both corrected cleanly with no loop. M3 was registered because it is a change to a declared rule that the
provider updates in place (same rule ID), which matches "configuration drift" in ver3 §9.3 more closely than a deletion
followed by re-creation. Times above did not decide the choice (SPEC-P8 P8-T1 C).

## Finding for P8-T4.1

`observe.sh` is nominally a 5 s poll but ran at about 7–8 s per poll (114 polls over about 15 min) because each poll makes
two AWS reads. When the provider corrects within one poll gap, the harness never sees the mutated state and reports
`MUTATION_NOT_OBSERVED` (dry trial 05, `P8-T2_DRIFT_LAB_20261207.md`). Fix in T4.1 before any official H4 run.
