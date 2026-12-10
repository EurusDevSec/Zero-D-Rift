---
id: SPEC-P8
title: Security Group remediation, RDS data recovery, pilot and campaign freeze
status: APPROVED_20261202 (owner approved D1–D17 as proposed on 02/12; Codex APPROVE round 3 `c44726c`)
phase: P8
start: 2026-12-02 (owner: "phải làm luôn phase 8")
deadline: proposal 2026-12-05 (D17, owner decides); report submission 09/12 is fixed
schedule_baseline: ROADMAP rebaseline 28/11 put P8 on 29/11; the joint window did not run (P7 ran alone on 02/12)
estimated_effort: 34-40 hours (ROADMAP allocates 24 h)
mode: Coach for drift (independent Security Group test first) and recovery, then Pair; Executor only for the harness once the scenarios are understood
canonical_scope: docs/de_cuong_tot_nghiep_ver3.md
linear: DRF-91 (T0), DRF-92 (T1), DRF-93 (T2), DRF-94 → DRF-95/96 (T3), DRF-97 → DRF-98/99/100 (T4), DRF-101 (T5); DRF-23/24/25 cancelled as superseded 02/12
authority: CONTRACT_APPROVED_20261202; local work allowed; no install, AWS apply or IAM change without approval; every AWS window needs its own owner execution approval
drafted_from: main at df275e4 (2026-11-16); refreshed against main a0885d7 (2026-12-02)
---

# 0. Status

**10/12:** P8-T0 to P8-T4 done (tags `campaign-v1`, `campaign-v1.1`); P8-T5 open (acceptance audit, owner
teach-back). Windows ran differently from the D17 plan: see the notes under D17 and §11.

Candidate of 02/12/2026. Started from the Fable draft of 16/11 (branch
`claude/specs-p5-p9-draft-ecc762`) and rechecked against `main` `a0885d7`: §2 now
records what P4–P7 actually proved, §9.1 adds D17 (schedule and windows), §5 adds
P8-T0 (the P7 carry-over), §11 uses the measured P7 window cost. Codex round 1 (REQUEST CHANGES, 2 HIGH,
4 MEDIUM) and round 2 (1 MEDIUM, 1 LOW) are answered in this revision (§9.3). Codex approved it in round 3 (`c44726c`).
The owner approved §9.1 as proposed on 02/12; this is the active P8 contract. Nothing in ver3 is
reduced.

**P7 carry-over (owner, 02/12: "phải làm cho bằng được").** SPEC-P7 scenario 1
(metrics stack pinned and bounded, read on EKS) is not accepted as a limit. It
runs in the first P8 window, before any P8 change to the cluster (P8-T0).

One finding from writing this draft needs the owner's attention before P8 and is
explained in §10: with the Crossplane AWS provider pinned in P3, a Security Group
rule that is **added** outside Git will probably **not** be removed. That is the
exact mutation ver3 §9.3 and H4 describe. It is a source reading, not a runtime
result; a short spike decides it.

# 1. Goal and boundaries

## Goal

Three results, in this order:

1. **Configuration remediation.** A Security Group managed by Crossplane is
   changed outside Git; the controller notices and puts it back; detection and
   remediation are timestamped (ver3 §6.6, §9.3; H4).
2. **Data recovery.** A separate PoC PostgreSQL instance loses data in a
   controlled incident; a recovery workflow restores it from a verified manual
   snapshot to a new instance, updates the connection secret, the application
   reconnects, and a checksum proves the data (ver3 §6.6, §9.4; H6).
3. **Pilot and freeze.** The test harness runs each experiment a few times end
   to end, cycle times are measured, every campaign precondition is met and a
   freeze record is approved (EXPERIMENT_PLAN §2, §12.2).

The two scenarios run independently, never inside one trial (ver3 §6.6). This is
the ver3 §12 exit criterion for P8: "Hai kịch bản độc lập pass; đo cycle time và
đủ preconditions trước freeze". Every run in P8 is a dry run (`official=false`).

Outcome trace: remediation and recovery are the third value group of the PoC
(ver3 §13 item 3); the freeze is the cross-cutting condition for all of P9.

## MUST deliverables

- `SPEC-P8` approved by the owner with decisions D1–D17 (§9.1) resolved.
- ADR for the drift mechanism: provider package, the registered mutation(s), poll
  interval, ownership of the lab Security Group. It closes "Crossplane
  management/deletion policy" for the EC2 path (SYSTEM_DESIGN §8).
- ADR for recovery: owner of the recovery database, incident type, automation
  level, secret and endpoint switch. It closes "Recovery RDS owner" (VERSION_MATRIX §3).
- Drift lab: provider package pinned by digest, lab Security Group and rule as
  platform objects, provider role and injector role in Terraform, mutation and
  observation scripts.
- Recovery lab: Terraform module for the source instance and roles, the recovery
  workflow script with approval steps and a refusal guard, sentinel writer and
  verifier, application deployment with its own secret.
- Runbooks `docs/runbooks/P8_SG_DRIFT.md` and `docs/runbooks/P8_RDS_RECOVERY.md`
  (the recovery runbook of ver3 §13 item 6), each with stop conditions, undo and
  "Tự thử".
- Test harness under `experiments/`: one runner per experiment, evidence bundle
  per EXPERIMENT_PLAN §8.1, redaction and secret scan, analysis script that
  produces the outputs of §9.3 from raw data and rejects synthetic rows.
- Pilot evidence and a cycle-time table; the P9 window plan and priced estimate
  derived from it.
- EXPERIMENT_PLAN 0.3.0 if any definition is sharpened (D13), approved by the
  owner before the freeze.
- Freeze record for the campaign and the Git tag of D15.
- Evidence under `docs/evidence/p8/`.

## Negative boundaries

1. Do not mix the two experiments in one trial. The sequential "double incident"
   is a demonstration only, after both tests are stable, and is never part of
   the dataset (ver3 §6.6).
2. Do not mutate any Security Group except the lab group. The cluster, node and
   database security groups are never a drift target (EXPERIMENT_PLAN §6.1).
3. Do not inject a rule that opens anything to the Internet. The lab group is
   attached to nothing and the injected rule uses a private, non-routable source.
4. Do not run a recovery action against the shared RAG database. The workflow
   must refuse it by name and by tag, and IAM must deny it (THREAT_MODEL T17).
   Because the incident itself is SQL, which IAM does not see, the workflow also
   takes the endpoint only from the instance it has just checked, connects only
   with the recovery-only SQL login, and checks the database's own identity row
   on the same connection right before any DDL (D6).
5. Do not start an incident before the snapshot is `available` and the sentinel
   checksum is recorded.
6. Do not call a restore a recovery. Success needs the checksum **and** the
   application reconnecting (ADR-0004 item 7).
7. Do not claim full automation. If a human approves a step, the report says so
   (ver3 §12.1).
8. Do not set a target for RTO or RPO, and do not revive the two-minute figure
   (ver3 H6, §14).
9. Do not change a metric, timeout, success rule or sample size because of a
   pilot result. A design change before the freeze is allowed only with an ADR
   or changelog entry that states the reason (ver3 §15.2).
10. Do not promote a pilot run to an official trial.
11. Do not install `provider-aws-rds`, `provider-aws-iam` or the whole AWS
    provider family; do not let Terraform and Crossplane manage the same
    resource (ADR-0003, ADR-0008).
12. Do not keep a recovery instance, a snapshot or a lab resource after its
    window except on the retain allowlist with an expiry (COST_PLAN §11.3).
13. Do not freeze with an unresolved precondition, an unresolved redaction
    finding or an unreviewed contract change.
14. Do not run an AWS window without a separate execution approval, a fresh cost,
    identity and quota check, a stop time and a teardown owner.

# 2. Giả định từ phase trước (kiểm lại khi vào phase)

| # | Assumption | Source today | Recheck |
|---|---|---|---|
| A1 | P4, P5, P6 and P7 are accepted on EKS | **Rechecked 02/12:** P4, P5, P6 audits accepted; P7 technically 7/8 (scenario 1 runs in P8-T0), Bills and delayed inventory 03/12 | `docs/evidence/p4`–`p7` acceptance audits |
| A2 | The AWS provider pin is still `v2.8.1` (family and S3) on Crossplane `2.4.3` | VERSION_MATRIX §7 | VERSION_MATRIX; a newer provider may change §10 |
| A3 | In that provider, `SecurityGroup` cannot declare inline rules; rules are separate managed resources | provider source at tag `v2.8.1`, read 2026-11-16 (§13 S1); **CRD read from the package by digest 02/12** (`P8-T1_PINS_20261202.md` §3): `SecurityGroup.spec.forProvider` has no `ingress`/`egress`; only `DefaultSecurityGroup` declares them inline | spike of P8-T1 C |
| A4 | The provider checks each resource for drift on a poll interval whose default is about 10 minutes and which can be set per provider | **Source-verified 02/12** (S4): EC2 provider binary flag `--poll`, default `10m`, jitter fixed at 5 % of it; `--sync` default `1h` | installed provider `--help` in P8-T1 B; spike |
| A5 | The P4 application can follow a database switch | **No, rechecked 02/12 in code (Codex round 1):** `serve.py` re-reads only username and password; every connect uses the host fixed from `DB_HOST` at start (`db.py` `connect`). A `DROP TABLE` raises no `OperationalError`, so nothing triggers a reconnect | P8-T3.1 changes `recovery-app` (D8) with a unit test; L2 proof with two databases; observed on EKS in P8-T3.2 |
| A6 | The P2 network has private DB subnets and a DB subnet group that can host one more small instance | ADR-0006; SPEC-P4 §2 | network module outputs |
| A7 | The shared-RDS shape and PostgreSQL minor pinned in P4-T1 B can be reused for the recovery instance | **Rechecked 02/12:** VERSION_MATRIX "P4 pins": PostgreSQL `17.11`, `db.t4g.micro` gp3, family `postgres17` default `rds.force_ssl=1` | orderable check before window 04/12 |
| A8 | Collectors, cost calculator and manifest writer from P7 exist; the isolation suite from P5 exists; both baseline runbooks and the profile from P7 exist | **Rechecked 02/12:** `experiments/lib/` (collect_timeline, timeline_normalize, cost_calc, export_metrics, export_redact, opencost_idle, metrics_stack_check, cost_input_recheck; 60 tests), profile `batch-cpu-small-v1` LOCKED, P5 suite on EKS. **Missing:** a writer for the full run manifest of EXPERIMENT_PLAN §8 (only the P7 `export_manifest.json` exists); P8-T4.1 adds it | repository |
| A9 | Both G/VT quotas are approved (the pilot runs one cost pair) | **No:** GPU quota denied; ADR-0009 runs batch on CPU (`CPU_SUBSTITUTE_FOR_GPU`) | ADR-0009; the pilot uses the CPU profile |
| A10 | R1 least privilege is still open; the Terraform role is AdministratorAccess | **Still open 02/12** (active context) | D14 |
| A11 | EXPERIMENT_PLAN is still v0.1.0 | **Corrected 02/12 (P8-T1 B):** the file is already contract `0.2.0` since 25/11 (ADR-0009 CPU amendment, P6-T1); the earlier "v0.1.0" read was wrong. The P8 amendment (D13) is therefore labelled **0.3.0** everywhere in this SPEC; content unchanged | read the YAML header, not §14 |
| A12 | Billing visibility chosen in SPEC-P7 D5 (tags, export) is switched on before the pilot | **Unknown 02/12:** the owner has not reported the cost allocation tag status (P7 window §4 item 11) | owner, read only, 03/12 |
| A13 | Argo CD polls Git about every 3 minutes by default and a refresh can be requested | **Source-verified 02/12** (S9): `timeout.reconciliation` 120 s + jitter 60 s at v3.5.7 | — |
| A14 | A restore of a small `db.t4g.micro` instance takes roughly 10–20 minutes | author's estimate, not measured | P8-T3.2 measures it |
| A15 | CloudTrail event history shows the mutation and the corrective API calls with caller and time, at no extra charge | **Doc-verified 02/12** (S8): management events, 90 days, no charge to view; delivery about 5 minutes on average | check in the spike |
| A16 | Enough of the 100 USD envelope and the 15 USD GPU and RDS lines remain | **02/12:** 2.39 USD read to 27/11; P7 window computed ≈ 1.44 USD (hours are an upper bound; `logging` and `other` not computed; Bills `PENDING`, 03/12); about 96 USD left. **10/12:** about 76 USD left (`docs/finops/COST_LEDGER.md` §5) | ledger on the day |

# 3. Learning objectives

By the end of P8 the owner should be able to:

1. Explain what a managed resource "owns" and why a controller only repairs what
   it owns; apply it to a rule that was added, removed or changed.
2. Explain what determines detection time (poll interval, events, API latency)
   and why a reported remediation time must name the poll interval.
3. Separate configuration remediation from data recovery: what each restores,
   what each cannot restore.
4. Define RTO and RPO for this experiment from its exact start and end events,
   and predict the RPO from the snapshot time.
5. Explain why a restore creates a new instance, what must be switched, and why a
   human approval stays in the workflow.
6. Explain every precondition of the freeze and why the rules are fixed before
   the first official trial.

# 4. Acceptance scenarios

```gherkin
Scenario: The drift target is isolated and owned
  Given the lab Security Group created by Crossplane from Git
  Then it is attached to no network interface
  And the provider identity can change only Security Groups tagged for the lab
  And the injector identity is a different principal with the same limit

Scenario: A registered mutation is detected and remediated
  Given the lab group equal to its desired state
  When the injector applies a registered mutation and AWS acknowledges it
  Then a controller event or log shows the divergence
  And AWS describes the group as equal to the desired state again within the stop limit
  And both times are recorded with their sources

Scenario: Remediation is clean
  Given a remediated trial
  Then every declared rule is still present and no other rule changed
  And no further corrective call happens during the observation period

Scenario: What the controller does not repair is reported
  Given a mutation the pinned provider does not own
  When it is applied
  Then the observed outcome is recorded as it is
  And it is neither counted as a pass nor hidden

Scenario: Recovery preconditions are proven
  Given the recovery source instance with sentinel data
  When a manual snapshot is taken
  Then the snapshot is available and the sentinel checksum is recorded before any incident
  And the shared RAG database is not part of the plan

Scenario: The workflow refuses the wrong target
  When the recovery workflow is pointed at the shared database or an untagged instance
  Then it stops before any change
  And IAM denies the call if the script check is bypassed

Scenario: The SQL incident cannot reach another database
  Given a recovery target whose name and tag are correct
  When the endpoint or the secret the workflow would use points to another database
  Then the workflow stops before the DROP
  And the other database is unchanged

Scenario: A controlled incident is recovered
  Given an approved incident on the recovery instance
  When the workflow restores the snapshot to a new instance and switches the secret
  Then the application reconnects without a redeploy
  And while the old instance still accepts connections, the application itself
      reports the nonce that exists only on the restored instance
  And the restored sentinel rows match the recorded checksum
  And RTO ends at the latest of: application healthy, application reporting the
      nonce, checksum PASS; RPO is computed from the registered events
  And a checksum FAIL fails the trial even if the application reported the nonce
  And the shared database is unchanged

Scenario: A failed recovery is a result
  Given a restore that does not finish, or a checksum that does not match
  Then the trial is recorded as failed with its error class
  And cleanup still runs

Scenario: Recovery leaves nothing behind
  When a trial ends
  Then the trial snapshot, the restored instance and temporary secrets are removed
  And the secret points back to the source, whose schema is reset for the next trial (D5)
  When the window ends
  Then the Terraform-owned source instance is destroyed by Terraform with its module
  And anything kept is on the retain allowlist with an expiry
  And inventory matches

Scenario: The harness produces a complete, reproducible bundle
  When a pilot run of each experiment finishes
  Then its bundle has manifest, events, inventories, acceptance, redacted logs, cost and hashes
  And the analysis script rebuilds every table from raw files
  And a synthetic row is rejected from every official figure

Scenario: The campaign can be frozen
  Given measured cycle times, a window plan, a priced estimate and every
        precondition of the experiment contract
  When the owner approves the freeze record
  Then it names the contract version, commit, definitions, run plan, pair mapping,
       digests, evidence paths and analysis version
  And the commit is tagged
```

# 5. Work breakdown

## P8-T0 — P7 carry-over: SPEC-P7 scenario 1 on EKS (0.5 h, first P8 window)

Runs right after both Argo CD applications of the metrics stack are Healthy and
before any P8 object is applied, so it reads the stack exactly as P7 defined it.

Pass rule: `RESULT: PASS` for M1–M6 **and** both `docs-qa` probes PASS, in the
same EKS window, before any P8 change. The batch is not rerun just to repeat
evidence.

- [x] `bash experiments/lib/metrics_stack_check.sh --context zdr-eks`, output kept
      (P7 runbook `P7_L3_WINDOW.md` step B3): `RESULT: PASS` M1…M6 required.
      PASS 07/12 (`docs/evidence/p8/P8-T0_EKS_20261207.md`).
- [x] RAG golden-path probe of `docs-qa` for both tenants: **both PASS** required
      (P7 audit scenario 1: sandboxes were `ACTIVE`, the probe was not recorded).
      Both PASS 07/12, 7/7 checks each (same file).
- [x] P7 audit §3 scenario 1 and §1 updated from this evidence, citing the P7
      platform smoke and batch suite PASS already recorded. 10/12: P7 audit now 8/8 scenarios.
- [ ] For P7 scenario 2 (not a condition of scenario 1): `export_metrics.sh` once
      with `includeIdle=true`, to see OpenCost's own idle row next to
      `opencost_idle.py`. Owner 10/12: run it at the start of window P9-1, read only, before the first trial
      (`FREEZE_RECORD_campaign-v1_ADDENDUM.md`).

## P8-T1 — Contract, decisions and the drift spike (6 h)

**A. SPEC, review, approval (1.5 h)** — recheck §2; second-agent review; owner
decides D1–D17 and the P8 gross cap.

**B. Pins and sources (1.5 h)**

- [x] `provider-aws-ec2` at the family's pinned version: digest, the kinds it
      installs for Security Groups, the fields of `SecurityGroup` and of each
      rule kind, read from the CRDs (not from examples).
- [x] Provider poll and sync flags and their defaults; how to set them through a
      `DeploymentRuntimeConfig`.
- [x] RDS: restore parameters, snapshot and instance pricing, engine minor,
      time to `available` as documented; Secrets Manager pricing.
- [x] VERSION_MATRIX gets a "P8 pins" section. Done 02/12 (PR #126,
      `docs/evidence/p8/P8-T1_PINS_20261202.md`); `--poll` value still `SOURCE_VERIFIED` until the pilot log line.

**C. Drift spike on EKS (1.5 h, a short approved window or the tail of another)**

Selection rule, committed before the window: the registered mutation is chosen
by reconcile ownership only (is it corrected, is the correction clean, does it
loop), never by how fast it was corrected. Times are recorded but do not decide.

One lab group, one declared inbound rule. Apply each mutation once and record
what the provider does and when:

- [x] M1 — add a foreign inbound rule (the ver3 §9.3 mutation). 07/12: NOT_CORRECTED.
- [x] M2 — revoke the declared rule. 07/12: corrected, 18.2 s, new rule ID.
- [x] M3 — change the declared rule in place. 07/12: corrected, 27.1 s, same rule ID.
      Evidence `docs/evidence/p8/P8-T1_DRIFT_SPIKE_20261207.md`.

Record for each: corrected or not, time to correction, events and log lines that
can serve as "detection", CloudTrail entries, any repeat correction. Evidence:
`docs/evidence/p8/P8-T1_DRIFT_SPIKE_<date>.md`. The owner predicts all three
first. Raw CloudTrail and describe output (caller ARN, group and rule IDs) stay
outside Git; the evidence holds only alias, UTC time, action and outcome.

**D. ADRs and contract 0.3.0 (1.5 h)** — drift mechanism (D1–D4) and recovery
(D5–D9), written from the spike result, accepted by the owner.

- [x] EXPERIMENT_PLAN 0.3.0, D13 items (c)–(i): drafted and approved by the owner
      before window 03/12. Approved 02/12 about 15:15Z (EXPERIMENT_PLAN §15.10, PR #126).
- [x] D13 items (a)–(b) (H4 mutation, its end event, the `--poll` value): written
      from the spike and approved by the owner right after it, **before the first
      dry trial of P8-T2 C** and before the pilot (a stop point in the window 03/12 runbook;
      without the approval P8-T2 C moves to a later window). If M2 or M3 is
      registered, the change is recorded under ver3 §15.2 and the M1 result is
      kept and reported on its own.

Gate: no drift or recovery implementation before part A; no H4 definition before
part C; no H4 dry trial before items (a)–(b) are approved.

## P8-T2 — Security Group remediation (6 h)

**A. Terraform and manifests (2.5 h)**

- [x] Module `drift-lab` behind `enable_drift_lab`: provider role (create,
      delete, authorize, revoke, modify and tag Security Groups limited by lab
      tag and VPC; describe actions as AWS requires) and injector role
      (authorize, revoke and modify on lab-tagged groups only).
- [x] Provider package in the allowlist of `gitops/check.sh`; runtime config with
      the poll interval of D2; lab group and rule(s) as an Argo CD application.
- [x] Plan assertions and IAM simulation: neither role can touch a group without
      the lab tag; guard tests.
- [x] `inventory.sh` counts lab groups. Local, 02/12 (DRF-93, `docs/evidence/p8/P8-T2_LOCAL_20261202.md`);
      plan 2 and `drift_iam_check.sh` on the real plan run in window 03/12.

**B. Scripts (1.5 h)**

- [x] `mutate.sh`: applies one registered mutation as the injector, logs request
      and response time in UTC, refuses any group without the lab tag.
- [x] `observe.sh`: polls AWS at the contract interval until desired state or
      stop limit; collects controller events and the provider log window;
      watches for repeat corrections for the observation period.
      Local, 02/12: offline stub test and unit tests; runbook `docs/runbooks/P8_SG_DRIFT.md`.

**C. L3 lab (2 h)** — with the owner, in an approved window.

- [x] Five dry trials of each registered mutation; times recorded as smoke.
      07/12: M3 ×5 timed + 1 excluded (`MUTATION_NOT_OBSERVED`, finding for T4.1)
      (`docs/evidence/p8/P8-T2_DRIFT_LAB_20261207.md`).
- [x] One trial of a mutation the provider does not own, if the ADR keeps one as
      a documented finding. 07/12: M1 NOT_CORRECTED.
- [x] Negative: injector against the node security group is denied. 07/12: `UnauthorizedOperation`.
- [x] Delete the lab objects through Git; group gone on AWS; teardown. 07/12: Application deleted (lab exists only
      in a window, deviation recorded), `p8_lab_security_groups` 0, inventory CLEAN (`docs/evidence/p8/P8_L3_WINDOW_20261207.md`).

## P8-T3 — RDS data recovery (9 h)

### P8-T3.1 — Module, workflow and kind rehearsal (5 h)

- [x] Module `recovery-lab` behind `enable_recovery_lab`: source instance per
      D9, its security group (5432 from the node group only), recovery operator
      role limited to instances and snapshots with the recovery name prefix,
      application role for the one recovery secret.
- [x] Sentinel writer: one row per second with sequence, UTC time and chained
      hash; a ledger of the same values kept outside the database.
- [x] Verifier: restored rows are a prefix of the ledger and the chain is valid;
      reports the last restored time.
- [x] `recover.sh`: preflight (target name and tag, snapshot `available`, ledger
      present) → approval prompt → incident per D6 (target check on the same
      connection) → restore with every parameter explicit (subnet group, security
      group, **DB parameter group = the source's**, class, storage type, not
      public, tags) → wait → **D9 configuration check of the restored instance**
      (engine version, class, storage type, encryption, not public, security
      group, parameter group, backup retention 0, no deletion protection) →
      write the trial nonce into `recovery_marker` on the restored instance →
      approval prompt → switch the secret's host → wait until the application
      reports the nonce (reconnect confirmed) → verifier → RTO end = the latest
      of application healthy, nonce reported and checksum PASS; a checksum FAIL
      fails the trial → write RTO, RPO and the event list.
- [x] Target binding for the SQL incident: the endpoint comes only from the
      describe result of the instance whose name and tag were just checked,
      never from input or a secret; the connection uses the recovery-only SQL
      login (absent on the shared database); on that connection, right before
      the DDL, the identity row in the database must equal the checked instance
      name.
- [x] Refusal guard and its tests: shared instance name, missing tag; **L2
      negative:** name and tag correct but endpoint or secret pointing to another
      database → stop before `DROP`, the other database unchanged.
- [x] Application: the P4 image as `recovery-app` in namespace `zdr-recovery`
      with the same guardrails as a tenant namespace, changed per D8: host and
      port read from the secret on each re-read; a changed host drops the open
      connection; the secret re-read every `SECRET_RELOAD_SECONDS` even without
      an error; the health response includes the `recovery_marker` nonce read on
      its current connection. Unit tests for each.
- [x] Cleanup and reset between trials (D5, D6): the workflow deletes the trial
      snapshot and the restored instance and switches the secret back to the
      source; the writer recreates its schema on the same Terraform-owned source
      (Terraform `-replace` only if the source is in doubt); the next trial
      starts only when inventory shows no recovery-prefix leftovers.
- [x] kind rehearsal with two in-cluster PostgreSQL instances standing in for
      "old" and "restored": the old one stays up and accepts connections; PASS
      only when the application itself reports the restored nonce, without a
      redeploy; verifier; RPO arithmetic. It proves nothing about RDS.
      Local, 03/12: rehearsed in Docker with three PostgreSQL servers, not in kind; open until the
      owner accepts that (`docs/evidence/p8/P8-T3_LOCAL_20261203.md`). **Owner accepted the Docker rehearsal
      in place of kind on 10/12**, answering "chấp nhận bản diễn tập recovery chạy bằng Docker với 3 PostgreSQL
      thay cho kind không?" with "Nhận Docker".

### P8-T3.2 — L3 lab (4 h)

- [x] Window request; source instance created; application healthy; writer on. 07/12, window P8-L3-20261207-01.
- [ ] Owner predicts RPO from the snapshot time before the first run. **Skipped by the owner** 07/12
      (no prediction questions during the window); moves to the P8-T5 teach-back.
- [x] Two dry recoveries end to end; restore duration, reconnect delay, RTO and
      RPO recorded as smoke; cycle time including cleanup recorded. 07/12: two PASS
      (`docs/evidence/p8/P8-T3_RECOVERY_20261207.md`).
- [x] Negative: workflow and IAM refuse the shared database name. 07/12: three `ok`.
- [x] One deliberately failed path (for example a wrong security group on
      restore) to see the failure class and the cleanup. 07/12: stopped at config check, secret unchanged.
- [x] Cleanup: instances, snapshots, secrets; teardown; inventory. 07/12: inventory CLEAN, `rds_*` and `secrets` 0.

Stop conditions: those of SPEC-P4, plus: restore not `available` after
60 minutes; more than two recovery instances alive; any change observed on the
shared database; a snapshot or instance without the recovery prefix.

## P8-T4 — Harness, pilot and freeze (13 h)

### P8-T4.1 — Runners and analysis (6 h)

- [x] Runners: `h1_rag`, `h2_batch` (also H3 and scale-down), `h4_drift`,
      `h5_pair` (baseline arm and optimized arm), `h6_recovery`,
      `baseline_manual` (sheet intake), `suite`. Each: preflight state check per
      EXPERIMENT_PLAN §4.2, clock check, inventory before, `t0`, end or timeout,
      acceptance map, cleanup, inventory after, bundle, hashes.
      08/12: `h1`, `h2`, `h4`, `h6`, `suite` in `experiments/run_trial.sh` (PR #133); preflight §4.2
      (state class per experiment, a wrong state stops before `t0` as `SAFETY_ABORT_BEFORE_T0`) added
      before the pilot. **Owner 08/12, "Chỉ phần ảnh hưởng window":** `h5_pair` and `baseline_manual`
      come after the pilot and before freeze (P8-T4.3); the pilot H5 baseline arm is typed the P7 way.
      09/12 after the pilot, branch `hoang/drf-99-p8-t4-h5-runners`: `h5_pair N PAIR planned|reserve` (the H2 path
      with the pair; a reserve arm is `H5_RESERVE_OPTIMIZED`, outside the H2/H3 sample, §15.3) and
      `baseline_manual N rag|batch SHEET [PAIR]` (preflight `batch_baseline` or `cold_request`, waits for the closed
      sheet, §5.4 stop rules as checks, counts from the sheet, H5 arm cost by §15.2). Offline tests 40/40.
- [x] `t0` for H1/H2: the time Argo CD first reports the target revision, read
      from its API; a refresh request before it is harness automation and is
      counted as an automated action. 08/12, PR #133 (`argo_t0`, refresh counted in `automated_actions_count`).
- [x] Run manifest writer for every field of EXPERIMENT_PLAN §8 (only the P7
      `export_manifest.json` exists today). 08/12: `trial.py bundle`, schema 1.2; every §8 group present
      (null where it does not apply or was not read), plus the §15.9 fields; offline test checks every field.
- [x] Redaction and secret scan with a synthetic marker secret (THREAT_MODEL T12). 08/12: identifier and
      secret patterns over every bundle file; each bundle first proves a fresh marker is detected; a hit moves
      the files to the raw folder and leaves `QUARANTINED.json` (kinds only), which `analyze` refuses.
- [x] Analysis script: ledger, summary, hypothesis decisions, charts, pair table,
      recovery table; nearest-rank p95; `x/20` success format; no literal result.
      08/12: all but the charts (PR #133). Charts after the pilot, before freeze (owner 08/12).
      09/12: `chart_durations.svg` (H1, H2, H4 against target and p95), `chart_h5_pairs.svg`, `chart_recovery.svg`
      (RTO and RPO in two panels), deterministic and hashed in `dataset_freeze.json`. The pair table also needs the
      H5 workload within 2,700 s (§6). Fix: a cost folder inside a bundle no longer makes `analyze` refuse the campaign.
- [x] Dry run of the whole analysis on a synthetic dataset; a test proves
      synthetic rows are excluded (EXPERIMENT_PLAN §13). 08/12, PR #133 (`trial.py synth`, `test_synthetic_never_counts`).

### P8-T4.2 — Pilot (4 h, one approved window)

- [x] First, if the owner took the D14 proposal: R1 least privilege applied and
      the access negatives rerun, before the pilot set. If D14 is deferred, the
      request for window 05/12 states that the campaign role is still broad.
      **D14 deferred by the owner on 08/12** (see the D14 row). The pilot request
      in `docs/runbooks/P8_PILOT_WINDOW.md` states that the role is still broad.
- [x] Pilot set per D12, all `official=false`, `WARMUP_NOT_OFFICIAL`.
      **09/12 (`P8-L3-20261209-01`):** H1 ×2, H2 ×2, H4 ×3 (M3), H6 ×1 and suite ×1 ran; the manual
      H5 baseline arm was dropped by the freeze rule, so pair `pilot-1` was INCOMPLETE.
      **09/12 (`P8-L3-20261209-02`, owner chose a second window):** the baseline arm ran PASS with the new
      runner `baseline_manual` (24 interactions, 49 commands, workload 310 s); pair `pilot-1` is `SPOT`.
      Evidence `docs/evidence/p8/P8-T4.2_PILOT_20261209.md`, `P8-T4.2_PILOT_BASELINE_20261209.md`.
- [x] Isolation suite once at the pilot commit. 09/12: 81/82, the one FAIL is harness finding F1.
- [x] Cycle-time table: per experiment, `t0` to end, cleanup, inventory, total;
      observed, not estimated. 09/12 evidence, "Trials and cycle times".
- [x] Harness defects fixed; each fix recorded. No target, timeout or rule
      changes. F1–F5 of the pilot fixed with offline tests and mutation checks, PR #139 (merged 09/12).

### P8-T4.3 — Preconditions and freeze (3 h)

- [x] R1 least privilege done before the pilot (P8-T4.2) or its deferral recorded
      (D14). Deferral recorded 08/12, D14 row.
- [x] Every item of EXPERIMENT_PLAN §2: clean Git and immutable commit; pinned
      versions and digests; Region, zones, instance types, capacity types,
      profile; clock check; inventory, Budget, remaining envelope, teardown
      owner; positive smoke for each path; timeouts, success checks, exclusion
      codes, evidence paths; no open redaction finding.
      09/12: `docs/experiments/FREEZE_RECORD_campaign-v1.md` §2, with what each P9 gate rechecks. Gap recorded:
      the F1–F5 fixes and the manual RAG baseline runner have not run on EKS (warm-ups, one declared H4 smoke).
- [x] EXPERIMENT_PLAN 0.3.0 (approved in P8-T1 D) unchanged since its approval. Last change `c5ebd53` (07/12).
- [x] Window plan and priced estimate for P9 from the cycle-time table; go or
      no-go against the remaining envelope. Freeze record §6: four windows plus one reserve window, about
      12.0 USD (14.5 with reserve), proposed cap 17 USD, go subject to the Bills of 10/12.
- [x] Freeze record; owner approval with timestamp; Git tag per D15.
      09/12: record `docs/experiments/FREEZE_RECORD_campaign-v1.md`, owner approval 15:15:38Z ("Duyệt, push PR").
      Box closes when the annotated tag `campaign-v1` is on the merge commit (owner's instruction).
      **Closed 09/12:** annotated tag `campaign-v1` on `648ce39` (merge of PR #141), owner instruction "Đã merge, gắn tag".

## P8-T5 — Acceptance: evidence, review, teach-back (3 h)

- [x] Acceptance audit in `docs/evidence/p8/`: scenario → evidence, the spike
      result and the ADRs, limits.
      **Closed 10/12:** `docs/evidence/p8/P8_ACCEPTANCE_AUDIT_20261210.md`: 12/12 scenarios met (two with recorded
      limits), technically passed; teach-back remains.
- [x] Delayed inventory and billing for every window; ledger updated.
      **Closed 10/12:** windows 05/12 (idle incident) and 07/12: delayed inventory CLEAN and Bills read 08/12
      (`P8_L3_WINDOW_20261207.md`); windows -01 and -02 of 09/12: delayed inventory CLEAN 04:38Z and 04:40Z, Bills
      read 10/12, change 2.17 USD (`P8-T4.2_PILOT_BASELINE_20261209.md`, freeze addendum A4). December credits
      21.19 USD, net 0.00; P8 total about 4.6–6.6 USD under the 8 USD cap, incident outside it; about 76 USD left.
      Ledger: `docs/finops/COST_LEDGER.md` §5 (December rows appended 10/12, review H2).
- [x] Independent review by the second agent, including the freeze record.
      **Closed 10/12:** separate Claude session on `campaign-v1.1` (2 HIGH, 5 MEDIUM, 8 LOW),
      `docs/evidence/p8/P8-T5_INDEPENDENT_REVIEW_20261210.md`; every finding answered there; owner approved addendum
      A5–A6 and accepted the §8 pilot gaps (A6) at 05:42:34Z.
- [ ] Owner teach-back on §7; learning status from demonstration only.

# 6. Verification tiers

| Tier | P8 use | Evidence |
|---|---|---|
| L0 | Unit tests of scripts and analysis, static checks, Terraform tests, plan assertions | commands, exit status |
| L1 | Synthetic dataset through the whole analysis | outputs, hashes |
| L2 | kind: provider package health and CRDs; recovery rehearsal with two local databases | run ID, observed |
| L3 | EKS: drift spike and lab, RDS recovery, pilot | approvals, bundles, inventory |
| L4 | Not used in P8; the freeze record is its entry condition | freeze record |

# 7. Teach-back questions

1. Someone adds a rule to the lab group by hand. Does Crossplane remove it? Why,
   in terms of what it owns?
2. Remediation took 48 seconds in one trial and 6 in the next. What explains the
   difference?
3. What does Argo CD do during a Security Group drift, and why?
4. The snapshot was taken at 10:00:00 and the incident happened at 10:02:30.
   What RPO do you expect, and what could make it larger?
5. After the restore the application still fails. Name three places to look, in
   order.
6. Why does the workflow ask a human twice, and what would have to be true to
   remove those prompts?
7. Why are the Security Group test and the database test never run together?
8. The pilot shows H1 at 7 minutes. What are you allowed to change before the
   freeze, and what are you not?

# 8. P8 completion rule

P8 is complete only when the drift scenario and the recovery scenario each have
L3 evidence from independent runs, the drift mechanism and its limits are
recorded in an accepted ADR, the recovery runbook has been executed by the owner,
the harness has produced a complete bundle for every experiment in the pilot,
cycle times are measured, every precondition of EXPERIMENT_PLAN §2 is met, the
freeze record is approved and tagged, teardown and delayed inventory are clean,
an independent review has recorded findings and limits, and the owner reaches
`PRACTICED` + `EXPLAINED` for reconciliation ownership, snapshot restore and
RTO/RPO. If a precondition is missing, the freeze moves; P9 does not start
(ver3 §12).

# 9. Decisions, traceability and tracking

## 9.1. Decisions (D1–D17) — approved by the owner as proposed, 2026-12-02 ("Duyệt tất cả")

D1 and D13 (a)–(b) are approved as rules: their concrete values are written after the spike and approved by the owner before the first P8-T2 C dry trial (P8-T1 D). Approval of the contract does not approve any AWS window; each window still needs its own execution approval (§1 negative boundary 14).

| ID | Decision | Proposal | Why | Alternative |
|---|---|---|---|---|
| D1 | The H4 mutation | Decide after the spike. If the spike confirms §10: register M2 or M3 (a change to a declared rule) as the H4 mutation through an ADR, EXPERIMENT_PLAN 0.3.0 and a ver3 §15.2 change record, approved before the first P8-T2 C dry trial; report M1 (added rule not removed) separately as a limitation with its own evidence. The choice follows reconcile ownership, never latency (P8-T1 C) | Keeps the pinned, already proven provider; the limit is a real finding about the tool | Keep M1 and add a mechanism that enforces an exclusive rule set: a newer provider resource if one exists, or the older community AWS provider whose Security Group has inline rules (a second, much larger provider package; compatibility unverified) |
| D2 | Poll interval | Set the EC2 provider's `--poll` explicitly (proposal 60 s; jitter 5 % of it is fixed in the binary), approved with D13 (a)–(b) before the first P8-T2 C dry trial, written in the run manifest and in the report next to every H4 number | Detection is poll-driven; with the 10-minute default (S4) H4 cannot be met and many trials would hit the 600 s stop | Provider default (H4 fails by design, reported as such) |
| D3 | Lab ownership | Crossplane `provider-aws-ec2` owns one lab Security Group and its rule(s), delivered by Argo CD as platform objects (no kro, not a golden-path request). Terraform owns the provider role and the injector role | VERSION_MATRIX §3 selected this package for exactly this experiment; one owner per resource | A kro graph around the group |
| D4 | Injector | A separate IAM role assumed from the owner's session, limited to lab-tagged groups | The actor is visible in CloudTrail as different from the controller; least privilege | The bootstrap role |
| D5 | Recovery database owner | Terraform owns the source instance, its security group and the roles; the workflow never deletes the source. The recovery workflow owns each trial's snapshot and restored instance and removes them, then switches the secret back. Between trials the source is reset by the writer recreating its schema (Terraform `-replace` if the source is in doubt). No Crossplane | A restore creates a new instance each trial; putting that in Terraform state means an apply per trial | Terraform per trial with a snapshot variable; or `provider-aws-rds` |
| D6 | Incident | Logical destruction: drop the sentinel and application tables on the source instance, acknowledged by SQL. The DDL runs only on a connection made with the recovery-only SQL login to the endpoint of the checked instance, after the identity row matches on that same connection. The damaged source is reset, not deleted (D5) | Exact `t0`; no waiting for an instance deletion; the common real-world case | Delete the instance without a final snapshot |
| D7 | Automation level | One script, two human approvals (before the incident, before the endpoint switch). Reported as "operator-approved runbook automation" | ver3 §5.3 and §12.1 keep a human approval | Remove the prompts after five clean dry runs (owner decides, with an ADR) |
| D8 | Application and switch | The P4 application as `recovery-app` in its own namespace with its own role and one secret. The workflow changes only the host in that secret. `recovery-app` reads host and port from the secret on each re-read, re-reads every `SECRET_RELOAD_SECONDS` without waiting for an error, and drops its connection when the host changes. The app's own health response reporting the restored instance's nonce, while the old instance is still up, is the **reconnect confirmation**, not the end event. RTO ends at the latest of: app healthy, nonce reported, checksum PASS (EXPERIMENT_PLAN §6 H6). A checksum FAIL fails the trial even after the nonce. The reload interval is recorded next to every RTO | ADR-0008 secret flow; no DNS component; P4 fixes the host at start and `DROP TABLE` closes no connection (A5) | A Route 53 record or ExternalDNS (new component) |
| D9 | Recovery instance shape | Same as the shared instance of SPEC-P4 D2: PostgreSQL 17 pinned minor, `db.t4g.micro`, Single-AZ, 20 GB gp3, encrypted, private, no automated backup, no deletion protection; restore passes the same storage type and the source's DB parameter group, and the restored instance is checked against this list before the switch | Priced; no post-restore backup delay; a storage change slows a restore | — |
| D10 | Sentinel and RPO | Writer adds a row every second; snapshot; writes continue for a fixed interval before the incident; RPO = incident time − last restored row time | Makes RPO non-zero and measurable from data, as EXPERIMENT_PLAN §6.1 defines it | Stop writes before the snapshot (RPO ≈ 0, less informative) |
| D11 | Harness shape | Bash runners and a small Python analysis script in `experiments/`, no framework, no service | Matches the existing scripts; reproducible offline | pytest harness (ver3 §7 allows either) |
| D12 | Pilot set | H1 × 2, H2 × 2, H4 × 3, one H5 pair, H6 × 1, suite × 1 | Every runner exercised; small enough for one window | A larger pilot |
| D13 | Contract 0.3.0 items | (a) H4 mutation and its end event; (b) poll interval as a recorded factor; (c) the per-run cost definition of SPEC-P7 D4; (d) H5: a pair counts toward the five only if its optimized arm ran on Spot, other pairs are reported separately; (e) scale-down end restated without change: the workload Pod object is gone (in any phase), the Node object is gone and the EC2 batch instance is `terminated`; the latest of the three; (f) which trials serve several metrics (five optimized cost arms inside the 20 batch trials; manual batch baseline runs as baseline arms); (g) trial order and tenant alternation; (h) the Argo CD `t0` source; (i) whether a window starts with a declared warm-up run per blueprint, since every window is a new cluster with a cold image cache | Each is a gap or ambiguity in v0.1.0 that would otherwise be decided after seeing data. Timing: (c)–(i) approved before window 03/12; (a)–(b) approved right after the spike, before the first P8-T2 C dry trial (P8-T1 D) | Leave v0.1.0 and decide case by case (not acceptable under ver3 §15.2) |
| D14 | R1 least privilege | Do it in P8 as the first step of P8-T4.2, before the pilot set, then rerun the access negatives | An IAM change after the freeze would invalidate the precondition "access tests rerun after IAM changes" | At DRF-29, with the campaign on the broad role; the request for window 05/12 and the report state it. **Owner 08/12: deferred**, verbatim: "d14 không thu hẹp vì phải chỉnh lại iam role khá nhiều cứ để vậy". The campaign runs on the broad Terraform role. Every window request and the report say so. R1 goes to the limitations and "Hướng phát triển". No IAM change before or after the freeze, so the access tests stay valid. |
| D15 | Freeze tag | Annotated tag `campaign-v1` on the frozen commit, pushed by the owner's instruction | ver3 §15.2 | Commit SHA only |
| D16 | P8 gross cap | 8 USD for all P8 windows and retries; GPU 0 (ADR-0009, quota denied) | §11 | — |
| D17 | Schedule and windows | Three L3 windows, named like P4 and P7 (run ID `P8-L3-<date>-01`): **window 03/12** (`P8-L3-20261203-01`) P8-T0 + drift spike + drift lab (same cluster, the spike decides D1 first); **window 04/12** (`P8-L3-20261204-01`) recovery lab; **window 05/12** (`P8-L3-20261205-01`) pilot and freeze. Local work (ADRs, modules, scripts, kind rehearsal, harness) between windows. P9 starts from the freeze; whether 20/20/20/5 trials fit before 09/12 is decided from the pilot cycle times, never by cutting samples | Fixed cost dominates (P7: about 14× variable), so fewer, fuller windows; the spike and the lab need the same objects | Four windows as drafted (spike alone), about 1.5 USD more fixed cost. **Actual (note 10/12):** window 03/12 and 04/12 did not run; `P8-L3-20261205-01` applied on 05/12 and was left running until 07/12 (cost incident, `P8_L3_WINDOW_20261207.md`); `P8-L3-20261207-01` ran P8-T0, spike, drift lab and recovery lab; `P8-L3-20261209-01` and `-02` ran the pilot (`P8-T4.2_PILOT_20261209.md`, `P8-T4.2_PILOT_BASELINE_20261209.md`); freeze 09/12, tag `campaign-v1`, addendum tag `campaign-v1.1` 10/12 |
| D18 | Request push by the trial runner (owner 2026-12-07 about 08:15Z, "Cho push, có guard") | `experiments/run_trial.sh` H1 and H2 commit the request and its removal and push them to `main` (two commits per trial). Guards in `push_request`: the change may touch only `gitops/requests/` and must pass `gitops/check.sh`; the message starts with `trial(<run id>)`; `RUN_ID` is a window run id and `EXPIRES_AT` is still ahead. The script cannot see an approval: running it only inside an approved window stays an operator rule. A bounded exception to AGENTS.md §6 "never push directly to `main`"; every other change still goes through a PR | A developer pushing a request is the golden path itself; Argo CD reads `main` | A separate request branch read by Argo CD (a GitOps change just before the freeze); the owner pushes by hand (adds manual interactions to every trial) |

## 9.2. Traceability

| Source requirement | Covered by |
|---|---|
| ver3 §6.6 independent experiments | negative boundary 1; separate runners |
| ver3 §6.6 `managementPolicies` from the pinned version only | P8-T1 B; ADR |
| ver3 §9.3 scripted, timestamped mutation; rule removed, valid rules kept, no loop | scenarios 2–4; §10; D1. If M2/M3 is registered, this row is met only as changed under ver3 §15.2, not as the original "added rule removed" text; M1 is reported separately |
| ver3 §9.4 steps 1–5 | scenarios 5–10; P8-T3 (two dry recoveries are smoke; the official 4/5 belongs to P9) |
| ver3 §10.1 drift detected and corrected automatically | scenario 2; §8 |
| ver3 §10.1 recovery runbook, checksum, reconnect | scenario 8; runbook |
| ver3 §12.1 keep approval if automation is not safe | D7 |
| EXPERIMENT_PLAN §2 preconditions | P8-T4.3 |
| EXPERIMENT_PLAN §6 H4 and H6 events | D1, D10; runners |
| EXPERIMENT_PLAN §12.2 freeze record | P8-T4.3 |
| THREAT_MODEL T17, T18 | scenarios 6, 7, 11 |
| DRF-23 | P8-T1 C, P8-T2 |
| DRF-24 | P8-T3 |
| DRF-25 | P8-T4 |

## 9.3. Independent review

Codex round 1 on `a539343` (02/12): REQUEST CHANGES, 2 HIGH (application switch,
SQL target guard) and 4 MEDIUM (scale-down end, H4 lock time, restore parameters
and source reset, D14 order) plus LOWs. Round 2 on `e61e070`: both HIGH and all
round 1 MEDIUM closed; REQUEST CHANGES for 1 MEDIUM (RTO end before checksum) and
1 LOW (§4 cleanup vs D5), both answered. Round 3 on `c44726c`: **APPROVE**, no new
finding. Recorded verbatim with the responses in
`docs/evidence/p8/P8_CODEX_REVIEW_SPEC_20261202.md`. The owner approved §9.1 as proposed on 02/12.

# 10. Why the H4 mutation may need to change

What ver3 and the contract say. ver3 §9.3: add an inbound rule outside the
desired state, then verify the rule is removed. EXPERIMENT_PLAN §6: the end event
is "injected rule absent and valid desired rules retained".

What the pinned provider does, from its source at tag `v2.8.1`
(`config/namespaced/ec2/config.go`, read 2026-11-16): for `aws_security_group`
it calls `config.MoveToStatus(r.TerraformResource, "ingress", "egress")` with the
comment "Mutually exclusive with aws_security_group_rule". So `SecurityGroup`
has no inline rules in its spec; rules are their own managed resources
(`SecurityGroupRule`, `SecurityGroupIngressRule`, `SecurityGroupEgressRule`).

What follows, as reasoning (not observed): a managed resource reconciles only the
external object it owns. A rule added by hand is owned by no managed resource,
and the group's own rule list is status only. The provider therefore has no
desired value to compare the extra rule against, and is expected to leave it in
place. A rule that **is** declared and is removed or changed by hand has an
owner and is expected to be put back. An "exclusive rule set" resource was not
found in the part of the provider's resource list that could be read (the file
was read to about 92 %).

What this draft does not know: the runtime behaviour on AWS; whether a newer
provider release adds an exclusive-rules resource; the provider's default poll
interval was read later from source (S4: `--poll`, 10 minutes). The spike of
P8-T1 C answers the first directly.

Consequences for the owner's decision D1:

| Option | H4 as written in ver3 | Cost |
|---|---|---|
| Register a change to a declared rule (M2 or M3) | The hypothesis text "returns to the declared state" still holds; the scenario text of §9.3 and the end event change, through an ADR and contract 0.3.0 before any official trial | The security story is weaker: an attacker's added rule is not reverted. This must be said in the report |
| Keep M1 and add an exclusive mechanism | Unchanged | A new provider or resource to pin, test and explain; possibly hundreds of extra CRDs on a small node (ver3 §6.2 warns against this) |
| Keep M1 with the pinned provider | Unchanged | H4 is expected to fail 0/20; a valid, honest result, but it uses 20 trials to show what the spike shows in one |

This draft recommends the first option together with one documented M1 trial as
a negative finding, and it is the owner's call. Whatever is chosen is fixed
right after the spike and before the first P8-T2 C dry trial (P8-T1 D); it is a design decision made before data collection, not a
change made after seeing results (ver3 §15.2).

Timing under the first option, as an expectation to test: with a poll interval
`P` and little else in the path, time to correction is roughly uniform between
0 and `P` plus a few seconds of API time, so p95 ≈ 0.95 × `P`. `P` = 60 s would
put p95 near one minute against the 120 s target; the provider default, if it is
10 minutes, would not meet the target and would exceed the 600 s stop in some
trials. The H4 result is therefore largely a statement about the configured
interval, and the report must present it that way.

# 11. Cost of P8

Measured rate (02/12): the P7 window cost about 1.44 USD computed for about 4.2 h
of stack life (EKS control plane 4.23 h), so about **0.34 USD per hour** of a full
stack including the P7 batch (EKS, two system nodes, shared RDS, NAT-free network;
P7 `window_cost.json`). Only the hours are an upper bound (Terraform logs);
`logging` and `other` are not computed and Bills are `PENDING`, so the total is
not a bound. Unit prices from COST_PLAN §5.2 (`db.t4g.micro` 0.016 USD/h, RDS gp3
0.115 USD/GB-month, snapshot 0.095 USD/GB-month) are rechecked before each window.

| Window (D17) | Stack hours | Other | Estimate |
|---|---:|---:|---:|
| window 03/12: P8-T0, spike, drift lab | 4.5 | — | 1.5 |
| window 04/12: recovery lab | 4.5 | up to 2 recovery instances × 4 h ≈ 0.15; snapshots and secrets in cents | 1.7 |
| window 05/12: pilot and freeze | 7 | recovery 0.10; CPU batch runs and one pair ≈ 0.10 | 2.6 |
| **Total** | | | **5.8** |

Proposed cap (D16): 8 USD, no GPU. One recovery trial costs about 0.05 USD outside
the cluster time.

**Actual (note 10/12).** The windows ran on 05/12, 07/12 and 09/12 (two), not as planned above (D17 note).
December Bills 10/12: 21.19 USD credits, net 0.00. P8 against its cap: about 4.6–6.6 USD (05/12 intended part
1–2, 07/12 1.4–2.4, 09/12 2.17 read by difference). The 05–07/12 idle overrun, about 13–15 USD (remainder
estimate), is a separate line outside the cap. Rows: `docs/finops/COST_LEDGER.md` §5.

# 12. Open risks

- **H4 as written may not be achievable with the pinned provider** (§10).
- **Poll interval dominates H4.** Choosing it is legitimate before the freeze and
  must be visible in the result.
- **Restore time is unknown** (A14) and sets the recovery cycle time and the P9
  plan. Lazy loading after restore can slow the first full read; the sentinel
  table is small.
- **Restore defaults.** Without explicit parameters a restored instance gets the
  default security group and parameter group (§13 S3). The workflow passes both,
  checks the D9 list before the switch, and the failed-path test shows what a
  wrong one looks like.
- **Leftover recovery resources.** Each trial creates an instance and a snapshot
  outside Terraform state. Name prefix, tags, inventory and the stop condition
  are the controls.
- **Reconnect behaviour** (A5, Codex round 1). The P4 application fixes the host
  at start and a `DROP TABLE` closes no connection, so without the D8 change it
  would keep using the old instance while the verifier checks the new one. D8 is
  a design change before the freeze; the reload interval adds to RTO and is
  reported with it.
- **SQL reaches what IAM does not.** The incident is a SQL statement; an IAM deny
  on RDS APIs cannot stop it on a wrong endpoint. The target binding of D6 and
  its L2 negative are the control.
- **Harness measuring itself.** Polling every 5 s adds up to 5 s of uncertainty
  (EXPERIMENT_PLAN §6); CloudTrail times are a cross-check, with their own
  delivery delay.
- **Pilot temptation.** A bad pilot number invites tuning. Only design changes
  with a recorded reason are allowed; targets, timeouts and rules are not.
- **R1 timing** (D14). Doing it late risks a failed apply close to the campaign;
  doing it never leaves the campaign on a broad role.
- **Effort.** 34–40 h against 24 h allocated: the harness and the freeze are
  larger than the ROADMAP line suggests. Nothing here is optional.
- **Schedule.** P8 starts 02/12 and the report is due 09/12. P8 alone is 34–40 h;
  the P9 campaign (20/20/20/5) follows the freeze. Whether it fits before 09/12 is
  known only from the pilot cycle times. A freeze at the end of 05/12 leaves three
  full days before 09/12, while ver3 estimated P9 alone at 44–48 h. Samples are
  never cut; anything that does
  not fit is reported as not done ("Hướng phát triển"), by the owner's decision.

# 13. Sources and dated facts (recheck at P8-T1)

| # | Fact | Source | Checked | Status |
|---|---|---|---|---|
| S1 | In `provider-upjet-aws` `v2.8.1`, `aws_security_group` has `ingress` and `egress` moved to status; separate rule resources exist | [provider source, tag v2.8.1](https://github.com/crossplane-contrib/provider-upjet-aws/blob/v2.8.1/config/namespaced/ec2/config.go) and `config/externalname.go` | 2026-11-16 | `SOURCE_VERIFIED` for the configuration; behaviour on AWS `UNVERIFIED` |
| S2 | Latest provider release `v2.9.0`; P3 pin `v2.8.1` | [provider releases](https://github.com/crossplane-contrib/provider-upjet-aws/releases); VERSION_MATRIX §7 | 2026-11-16; 2026-11-05 | `SOURCE_VERIFIED` |
| S3 | A snapshot restore always creates a new DB instance; the default security group and parameter group apply unless specified; data loads lazily after `available`; changing storage type slows the restore | [RDS: restoring to a DB instance](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_RestoreFromSnapshot.html) | 2026-11-16 | `DOC_VERIFIED` |
| S4 | EC2 provider flags: `--poll` default `10m` (per resource), jitter 5 % of it hard-coded; `--sync` default `1h`; `--max-reconcile-rate` default `100` | [`cmd/provider/ec2/zz_main.go`, tag v2.8.1](https://github.com/crossplane-contrib/provider-upjet-aws/blob/v2.8.1/cmd/provider/ec2/zz_main.go) | 2026-12-02 | `SOURCE_VERIFIED`; installed `--help` in P8-T1 B |
| S5 | `db.t4g.micro` 0.016 USD/h; RDS gp3 0.115 USD/GB-month; extra backup storage 0.095 USD/GB-month | COST_PLAN §5.2 | 2026-09-28 | `PRICE_API_VERIFIED`; recheck |
| S6 | Secrets Manager: 0.40 USD per secret-month; 0.05 USD per 10 000 API requests | AWS public price list `AWSSecretsManager`, `us-east-1`, publication 2026-11-25 | 2026-12-02 | `PRICE_LIST_VERIFIED` |
| S7 | RDS restore duration for this shape | — | not measured | `ASSUMPTION` |
| S8 | CloudTrail event history: last 90 days of management events per Region, no charge to view, no data events; delivery within about 5 minutes on average | AWS CloudTrail User Guide ("How CloudTrail works", "Working with CloudTrail event history") | 2026-12-02 | `DOC_VERIFIED` |
| S9 | Argo CD v3.5.7: `timeout.reconciliation: 120s`, `timeout.reconciliation.jitter: 60s`; Application `status.history[].deployStartedAt` per revision | `docs/operator-manual/argocd-cm.yaml` and `pkg/apis/application/v1alpha1/types.go` at v3.5.7 | 2026-12-02 | `SOURCE_VERIFIED` |
