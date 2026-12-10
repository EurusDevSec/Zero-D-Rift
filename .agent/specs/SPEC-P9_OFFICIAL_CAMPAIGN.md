---
id: SPEC-P9
title: Official campaign — trials, cleanup, evidence, raw analysis, billing append and dataset freeze
status: APPROVED_20261210 (owner approved D1–D16 as proposed, 2026-12-10T05:59:55Z: "Duyệt, push PR")
phase: P9
start: 2026-12-10
deadline: windows 10–11/12 (D14, owner decides); P9-R if triggered, Bills reading and dataset freeze 12/12
schedule_baseline: ver3 §12 dates (20–28/11) are past; P8 freeze approved 09/12, addendum A5–A6 approved 10/12
estimated_effort: about 34 h, of which 22–26 h inside AWS windows (freeze record §6 and addendum A5)
mode: Executor for the frozen harness (Claude runs the queue); the owner performs every manual baseline, every H6 approval, every MFA refresh and every window approval
canonical_scope: docs/de_cuong_tot_nghiep_ver3.md
linear: DRF-102 (T1), DRF-103 (T2), DRF-104 → DRF-105/106/107 (T3), DRF-108 (T4), DRF-109 (T5), DRF-110 (T6); DRF-26/27/28 (cancelled 02/12) marked superseded 10/12
authority: CONTRACT_APPROVED_20261210; each AWS window still needs its own owner approval and cap; no IAM, backend or quota change
drafted_from: Fable draft DRAFT_FABLE_20261116 (branch claude/specs-p5-p9-draft-ecc762); refreshed against main 2356e0d (2026-12-10)
---

# 0. Status

**Approved 2026-12-10T05:59:55Z.** Owner answer, verbatim, to the question "Bạn duyệt SPEC-P9 (D1–D16), để mình
push, mở PR rồi tách Linear?": "Duyệt, push PR". D14 takes the main date plan (10/12 P9-1 and P9-2, 11/12 P9-3 and
P9-4); every window still needs its own approval and cap.

Candidate of 10/12/2026. Started from the Fable draft of 16/11 and rewritten against the locked sources:

- `docs/experiments/FREEZE_RECORD_campaign-v1.md` (approved 09/12 15:15:38Z, tag `campaign-v1` → `648ce39`);
- `docs/experiments/FREEZE_RECORD_campaign-v1_ADDENDUM.md` A1–A6 (tag `campaign-v1.1` → `6956854`; A5–A6 approved
  10/12 05:42:34Z, documents only);
- `docs/experiments/EXPERIMENT_PLAN.md` 0.3.0 (§15 items (a)–(i) approved);
- P8 evidence in `docs/evidence/p8/`: pilot cycle times (`P8-T4.2_PILOT_20261209.md`,
  `P8-T4.2_PILOT_BASELINE_20261209.md`), Bills 10/12 (addendum A4), acceptance audit
  (`P8_ACCEPTANCE_AUDIT_20261210.md`), independent review (`P8-T5_INDEPENDENT_REVIEW_20261210.md`).

What changed from the draft: GPU is gone (CPU substitute, ADR-0009); the six planned windows become the four windows plus
one conditional reserve window of freeze record §6; every planning number of the draft's §10 is replaced by the measured
pilot values; the draft's D1–D13 are resolved by the freeze where the freeze already decided them (§9.1).

This SPEC adds no feature and changes no definition. Sample sizes, timeouts, targets, success rules, exclusion codes,
profile, pair mapping and order are those of the freeze record and its addendum. **Where this SPEC and the freeze
disagree, the freeze wins.**

# 1. Goal and boundaries

## Goal

Execute the frozen campaign `campaign-v1` and end with a dataset someone else can check:

- every registered sample collected (§4), failed trials included;
- one immutable bundle per run, with manifest and hashes;
- every AWS window closed with teardown and `RESULT: CLEAN` in the same session;
- raw analysis reproduced from the files by `trial.py analyze`, with `PASS`, `FAIL` or `INCONCLUSIVE` for each
  hypothesis (H1, H2, H4, H5, H6; H3 as the success rate inside H1 and H2);
- Bills read by the owner and appended as a dated file, then a dataset freeze and a tag.

ver3 §12 exit criterion for P9: "Đủ sample theo contract; giữ failed trials, run manifests và raw evidence"; for the
cost append: "Chỉ freeze khi đủ sample và cost evidence; thiếu dữ liệu vẫn PENDING/INCONCLUSIVE".

A hypothesis that is not met does not make P9 fail (ver3 §4.3). An incomplete, edited or unreproducible dataset does.

## MUST deliverables

- `SPEC-P9` approved by the owner, D1–D16 (§9.1) resolved.
- One window request per window (runbook `docs/runbooks/P9_WINDOW.md`, written after approval, P9-T1) and one owner
  approval with a cap per window.
- Bundles for every official run under `experiments/runs/campaign-v1/<run_id>/` (EXPERIMENT_PLAN §8.1); redacted
  bundles in Git, raw files outside Git (D5).
- Ten manual baseline sheets (5 RAG, 5 batch) plus any reserve-pair baseline sheets.
- One evidence file per window in `docs/evidence/p9/`: approval quote, gate reads, run list with outcomes, deviations,
  teardown, inventory, cost estimate.
- Campaign outputs of `trial.py analyze`: ledger, summary, decisions, `pairs.csv`, `recovery.csv`, three charts,
  `dataset_freeze.json`.
- Exclusion record: each excluded run with its code, evidence and the owner's decision before the primary analysis.
- Bills reading file of 12/12 (and later appends); `docs/finops/COST_LEDGER.md` P9 rows.
- `export_metrics.sh includeIdle=true` output from the start of P9-1 (addendum A3), closing DRF-91.
- Tag `dataset-v1` on the dataset freeze commit (D9).

## Negative boundaries

1. No official trial without: tag `campaign-v1.1`, the A5 gate read printing nothing, and a window approval dated that
   day.
2. No change to code, manifests, images, versions, profile, timeouts, success rules or exclusion codes during the
   campaign. A harness failure is recorded (`EVIDENCE_PIPELINE_FAILURE`, or `SAFETY_ABORT_BEFORE_T0` before `t0`);
   its fix is a material change and a new campaign version whose trials never mix with `campaign-v1` (freeze §7,
   EXPERIMENT_PLAN §12.2). No in-window hotfix (unlike pilot F2).
3. No deleted, overwritten or edited trial, event or timestamp. Redaction writes a new file and keeps the raw hash.
4. No exclusion outside the registered codes, and never because a result is bad. A timeout, capacity error or
   controller error after `t0` is an included failure (EXPERIMENT_PLAN §11.1).
5. No early stop of a block because the answer looks clear; no trials beyond the registered count except
   replacements for excluded runs (numbering A5 L2) and reserve pairs by the §15.3 trigger.
6. No pair formed or re-formed after a cost is seen. Mapping: freeze §5 with A5 reserve numbers.
7. No On-Demand run labelled Spot, no CPU run labelled GPU, no warm-up, smoke or pilot run counted.
8. No zero for billing not yet read; no freeze while a required cost is missing unless the affected result is
   `PENDING` or `INCONCLUSIVE`.
9. No number typed by hand into the report, a slide or a script. Results come from the analysis output, and are called
   results only after the dataset freeze (ver3 §15.1).
10. No AWS resource kept between windows, overnight or "to save setup time". A window never ends without
    `down.sh` and `RESULT: CLEAN` in the same session (cold memory, 05/12 incident).
11. No manual baseline, H6 approval, MFA refresh or window approval by an agent.
12. No account ID, ARN, IP, endpoint, node name, queue URL or resource ID in Git, Linear, evidence or chat.
13. No sample, timeout, cleanup or learning gate cut to keep a date (ver3 §12.1). If the plan does not fit, the date
    moves.
14. No self-test or prediction question to the owner during a window; only approvals, MFA cues and the H6 prompts.
15. No AWS Cost Explorer API call; the owner reads the Bills page.

# 2. Assumptions from earlier phases (rechecked 10/12)

| # | Assumption (draft) | State on 10/12 | Evidence | Still to do |
|---|---|---|---|---|
| A1 | Freeze record exists, approved, tagged | **MET** | approved 09/12 15:15:38Z; `campaign-v1` → `648ce39`; `campaign-v1.1` → `6956854`; A5–A6 approved 10/12 05:42:34Z | A5 gate read at every window gate |
| A2 | EXPERIMENT_PLAN at the frozen version, settling H4 mutation, Spot rule, scale-down, shared trials, order, `t0`, warm-up | **MET** | 0.3.0 §15.1–15.8, all approved (H4 = M3, poll 60 s) | none |
| A3 | Harness produced complete bundles for every experiment in the pilot; analysis ran | **MET WITH ACCEPTED GAPS** | audit §1; suite bundle quarantined (F4 fixed), RAG manual runner not run on EKS, F1–F5 not run on EKS; owner accepted (A6) | first EKS runs of those paths happen inside P9 (§11 risk 1) |
| A4 | Pilot cycle times close to the planning values | **REPLACED** | measured values in freeze §6; §10 below uses them | none |
| A5 | GPU G/VT quotas approved | **SUPERSEDED** | CPU substitute (ADR-0009); batch on `m6i/m5/c6i.large` Spot then On-Demand (freeze §2 row 3) | read the standard On-Demand and Spot vCPU quota values at the P9-1 gate (read only) |
| A6 | Pinned charts, images and AMI still pullable | **RECHECK PER WINDOW** | all pulled on 09/12 (pilot); pulls are by digest | a failed pull stops the window before any trial; it is a build failure, not a trial |
| A7 | Kubernetes 1.35 in EKS standard support for the campaign | **MET (read 31/10)** | `aws eks describe-cluster-versions --cluster-versions 1.35` returned `STANDARD_SUPPORT`, standard support ends 2027-03-27 (`docs/evidence/p2/DRF9_EKS_PLAN_20261031.md`); pilot ran 1.35 on 09/12 | none; the campaign ends months before that date |
| A8 | Envelope covers the P9 cap and P10–P11, in total and per category | **MET (total), TIGHT (EC2)** | about 76 USD left (A4); cap 17 leaves about 59. Per ver3 §11 category, estimates: EKS ≤ 8.5 of 25 used, P9 adds about 2.6; EC2 ≤ 14.3 of 25 used, P9 adds about 5.5 | recorded as risk §11.6 |
| A9 | Billing visibility on | **MET** | owner read the Bills page 08/12 and 10/12; no Cost Explorer API | read 12/12 (D8) |
| A10 | R1 least privilege done or deferred as a stated limit | **MET as limit** | D14 deferred by the owner 08/12; broad Terraform role; no IAM change | goes to the report limits |
| A11 | MFA session 1 h; refresh works in a long window | **MET, corrected** | usable about 45 min (`credential_process` prompts about 15 min before expiry); refresh only with no command running (cold memory) | D13 rule |
| A12 | Owner can give the window days and perform the manual runs | **OPEN, owner** | plan needs about 22 h of windows over 10–11/12, the owner present for every MFA refresh, 10 manual runs and 10 H6 approvals | D14 |
| A13 | Raw evidence on the owner's machine with one copy elsewhere | **PARTLY** | P8 raw stays in `~/zdr-p8-raw/` outside Git; no second copy recorded | D5 |

# 3. Learning objectives

By the end of P9 the owner should be able to:

1. Explain for any run in the ledger why it is included, failed or excluded.
2. Compute p50 and nearest-rank p95 by hand for one experiment and say what 20 or 5 samples can and cannot support.
3. Explain why a timeout after `t0` counts against the success rate.
4. Explain why the rules were frozen before the data, and what would have biased the result otherwise.
5. Read each hypothesis decision and state the result with its limits, including the ones not met.
6. Explain why the H5 result is a ratio of computed per-arm costs, why Bills only reconcile it per window, and what
   `PENDING` means.

Teach-back: one combined P7–P9 session after P9 (owner 10/12), opening with the RPO prediction that was skipped in P8
(§7). No question of this kind is asked inside a window.

# 4. Registered samples and acceptance scenarios

Minimum included official samples (ver3 §8.2, freeze §4). None may be reduced.

| Experiment id | Included official runs | Window | Serves |
|---|---:|---|---|
| `H1_RAG_PROVISIONING` | 20 | P9-1 | H1, H3 (RAG) |
| `ISOLATION_SUITE` | 1 | P9-1 | isolation and policy pass rate |
| `BASELINE_RAG_MANUAL` | 5 | P9-1 | manual interaction counts |
| `H2_BATCH_READINESS` | 20 (n=1–10 in P9-2, 11–20 in P9-3) | P9-2, P9-3 | H2, H3 (batch), node scale-down |
| `BASELINE_BATCH_MANUAL` | 5 (pairs 1–5) | P9-2, P9-3 | H5 baseline arm, manual interaction counts |
| H5 pairs | 5 planned inside the H2 sample (n=1, 2, 3, 11, 12); up to 3 reserve | P9-2, P9-3, P9-R | H5 |
| `H4_DRIFT_REMEDIATION` (M3, poll 60 s) | 20 | P9-4 | H4, drift detection |
| `H6_RECOVERY` | 5 | P9-4 | H6 (RTO, RPO) |
| Teardown inventory | every window, immediate and next day | all | teardown evidence |

Total registered official runs: 20 + 1 + 5 + 20 + 5 + 20 + 5 = **76** (75 trials plus the suite), with the five H5
optimized arms inside the 20 H2 runs. Warm-ups (N 901–905, A5 L1) are never counted.

```gherkin
Scenario: A window starts only from the freeze
  Given tag campaign-v1.1 and the owner's approval of this window with its cap
  When the gate runs
  Then the A5 gate read prints nothing
  And `git status --short -- tests docs/runbooks` prints nothing
  And inventory is CLEAN, plan count and plan_assert pass, the IP allowlist is current
  And no official run has a t0 before the gate record

Scenario: Each blueprint is warmed before it is counted
  Given a window that measures a blueprint
  When the platform is healthy
  Then one declared warm-up runs first with WARMUP=1 and its A5 number
  And P9-4 runs one declared H4 smoke (N=904) before H4 n=1
  And none of them appears in an official figure

Scenario: Every run is a complete, immutable bundle
  When an official run ends in success, failure, timeout or safety abort
  Then its bundle has manifest, facts, events, acceptance, inventories, redacted logs, cost for H5 arms and hashes
  And a bundle the T12 scanner quarantines is kept outside Git and recorded by hand

Scenario: Samples are complete
  When the last window ends
  Then each experiment has at least its registered number of included runs
  And the ledger shows attempted, included, excluded and failed for each

Scenario: Failures and exclusions are honest
  Given a run that failed after t0
  Then it stays included and counts in the success rate
  Given a run with a registered exclusion code
  Then it is kept with code and evidence, decided by the owner before the primary analysis,
       and replaced by the next unused number of the same parity (A5 L2)

Scenario: Cost pairs are pre-matched
  Given the pair mapping and order of freeze §5 with the A5 reserve numbers
  Then each arm records its instance type, zone and capacity type
  And a reserve pair runs only when an earlier pair is ON_DEMAND_FALLBACK or INCOMPLETE
  And no pair runs once five SPOT pairs exist, and none after pair 8

Scenario: Manual baselines are the owner's
  When each manual run is performed from its frozen runbook
  Then the owner types it in their own terminal, the sheet is complete by the counting rule,
       and the runner applies the same acceptance checks as the platform path

Scenario: Trials fit the MFA session
  When the queue reaches a trial
  Then it starts only if the session has at least the trial's planned time plus 900 s left
  And otherwise the queue stops and asks for a refresh with no command running

Scenario: Every window ends clean
  When a window reaches its last run or its freeze-new-create time
  Then evidence is exported and down.sh runs to RESULT: CLEAN in the same session
  And the next day's inventory is CLEAN

Scenario: The analysis is reproducible
  Given only the bundles and trial.py at campaign-v1.1
  When `trial.py analyze` runs twice on a clean checkout
  Then both runs give identical outputs with a decision for H1, H2, H4, H5 and H6
  And warm-up, smoke, pilot and synthetic rows are in no official figure

Scenario: Billing is appended, not rewritten
  When the owner reads Bills on 12/12 (and later)
  Then each reading is a new dated file
  And no run outcome or event time changes
  And a cost not yet visible is PENDING

Scenario: The dataset is frozen
  Given complete samples and cost evidence reconciled or explicitly PENDING
  When the freeze is made
  Then ledger, decisions and hashes are locked, the secret scan passes,
       dataset_freeze.json lists every file with its hash, and dataset-v1 tags the commit
```

# 5. Work breakdown

Window labels P9-1 … P9-R are the freeze record's plan labels. Each window's AWS run id is `P9-L3-YYYYMMDD-NN`
(day of the window, `-01` for the first window that day). Times are freeze §6 planned minutes.

## P9-T1 — Contract and campaign gate (3 h)

- [ ] This SPEC approved; phase gate in Linear (LINEAR_DELIVERY checklist).
- [ ] `docs/runbooks/P9_WINDOW.md`: one window request template, the gate commands (§6), the queue order per window
      (freeze §5), the MFA rule (D13), the teardown and the undo. Request for P9-1 filled in first.
- [ ] Window queue script (D15): outside the frozen paths, records its own `sha256` in the window evidence, calls only
      `run_trial.sh` with the frozen arguments, and applies the D13 check before each trial. Dry run offline once
      with every external script called for real (cold memory: `MSYS_NO_PATHCONV` lesson).
- [ ] Each window still gets its own approval and cap on its day.

Done when: SPEC approved, Linear split, runbook merged, P9-1 request ready for the owner.

## P9-T2 — Window P9-1: RAG (about 3.9 h)

Order (freeze §5, A3, A5): gate → apply and platform → `export_metrics.sh includeIdle=true` (read only, about 5 min,
not a trial) → RAG warm-up `h1` N=901 → suite ×1 (control phase, then `suite 1 <control file>`) → H1 n=1…20
(odd `tenant-a`, even `tenant-b`) → `BASELINE_RAG_MANUAL` n=1…5 (owner types `BASELINE_RAG_MANUAL.md`, `tenant-a`) →
evidence export → `down.sh` → `RESULT: CLEAN`.

- The RAG baseline stays after H1 (A6: a fault in its first EKS run costs no H1 trial). The freeze-new-create time of
  P9-1 is set so the five manual runs (75 min) always fit after H1 (§10.2).
- Done when: 20 H1 + 1 suite + 5 RAG baselines attempted and in the ledger (replacements included), includeIdle output
  stored (DRF-91 can close), window evidence file, CLEAN.

## P9-T3 — Batch windows: H2, scale-down, H5 pairs

### P9-T3.1 — Window P9-2: pairs 1–3, H2 n=1–10 (about 6.1 h)

Order: batch warm-up `h2` N=902 → **pair 1**: `baseline_manual 1 batch <sheet> p1` → `h2 1 p1` → **pair 2**:
`h2 2 p2` → `baseline_manual 2 batch <sheet> p2` → **pair 3**: `baseline_manual 3 … p3` → `h2 3 p3` → H2 n=4…10.
The H2 trial after a pair arm waits for that arm's cost window to close (§15.5).

### P9-T3.2 — Window P9-3: pairs 4–5, H2 n=11–20 (about 5.2 h)

Order: batch warm-up N=903 → **pair 4**: `h2 11 p4` → `baseline_manual 4 … p4` → **pair 5**: `baseline_manual 5 … p5`
→ `h2 12 p5` → H2 n=13…20.

### P9-T3.3 — Window P9-R: reserve pairs (only if triggered, up to about 4.5 h)

Runs only if a pair of P9-2 or P9-3 ended `ON_DEMAND_FALLBACK` or `INCOMPLETE`, known from `capacity_type` and
completion, never from a ratio. Order: batch warm-up N=905 → pair 6 (`h5_pair 96 p6 reserve` then baseline n=6) →
pair 7 (baseline n=7 then `h5_pair 97 p7 reserve`) → pair 8 (`h5_pair 98 p8 reserve` then baseline n=8), stopping as
soon as five `SPOT` pairs exist. Not triggered: the issue is closed as not needed, with the pair classes as evidence.

For all three: every arm records instance type, zone and capacity type; an On-Demand fallback is recorded, never
relabelled. Manual arms are early in the window (freeze order already does this) and start on a fresh MFA session
(D13). Close with the AWS-side check that no batch instance, volume, launch template or Spot request remains
(`down.sh` inventory).

## P9-T4 — Window P9-4: H4 and H6 (about 6.4 h)

Order: gate → apply with both labs (drift and recovery, plan 110) → declared H4 smoke `h4` N=904 (`WARMUP=1`, first
EKS run of the F5 observer) → H4 n=1…20 (M3, poll 60 s, `drift_clean` before each, 300 s watch after each) →
H6 n=1…5 (`recovery_clean` before each, snapshot `available`, the owner types both approvals in their own terminal,
cleanup of instance and snapshot after each) → evidence → `down.sh` (lab steps first) → CLEAN.

- The two experiments never share a trial. H6 after H4 keeps the order of freeze §5.
- Done when: 20 H4 + 5 H6 attempted and in the ledger, no recovery instance, snapshot or lab group left, CLEAN.

## P9-T5 — Analysis, Bills append and dataset freeze (12/12, about 5 h)

- [ ] Delayed inventory for every P9 window (`down.sh 8 8`), CLEAN.
- [ ] Ledger complete: every attempted run present once, including failed, excluded, warm-up and smoke.
- [ ] Exclusion review: each proposed exclusion with code and evidence, decided by the owner **before** the primary
      analysis runs.
- [ ] `trial.py analyze` on a clean checkout, twice; hashes compared; tool versions recorded.
- [ ] Owner reads Bills 12/12; reading appended as a dated file; per-window reconciliation of computed variable
      compute against Bills differences (§15.2 tolerance: larger of 5 % and 0.02 USD); a window not yet visible is
      `PENDING`. COST_LEDGER P9 rows.
- [ ] Dataset freeze (EXPERIMENT_PLAN §12.3): `dataset_freeze.json`, secret scan, outputs stored, tag `dataset-v1` on
      the owner's instruction (D9). A later Bills reading is a new append file, never an edit.

## P9-T6 — Acceptance: evidence, review, teach-back (about 3 h)

- [ ] Evidence index `docs/evidence/p9/P9_ACCEPTANCE_AUDIT_<date>.md`: scenario → evidence, counts, deviations, limits.
- [ ] Independent review by a separate Claude session (same model family, stated as such): sampled bundles,
      exclusions, reproducibility of the analysis, redaction.
- [ ] Owner teach-back P7–P9 (one session), opening with the RPO prediction; learning status from demonstration only.

# 6. Verification tiers and the window gate

| Tier | P9 use | Evidence |
|---|---|---|
| L0 | A5 gate read; `git status` on `tests docs/runbooks`; manifest schema; hashes; T12 scan in every bundle | command output, exit status |
| L1 | Offline tests at the campaign commit (pytest, `run_trial_offline.sh`, `down_offline.sh`, drift offline); queue script dry run | results in the P9-T1 evidence |
| L3 | Window build, warm-ups, suite, teardown, inventory | window evidence files |
| L4 | Official runs | bundles, ledger, freeze files |

Gate of every window (read only, before apply):

```bash
git fetch -q origin && git diff --stat campaign-v1.1 origin/main -- infra gitops ':!gitops/requests' workloads \
  experiments ':!experiments/runs' tests docs/experiments/EXPERIMENT_PLAN.md 'docs/runbooks/BASELINE_*'   # prints nothing
git status --short -- tests docs/runbooks                                                                   # prints nothing
bash infra/terraform/scripts/inventory.sh                                                                   # RESULT: CLEAN
```

plus `gitops/check.sh` PASS, the IP allowlist in `run.tfvars`, plan count (96 base; 110 with both labs in P9-4) and
`plan_assert.sh` PASS, MFA freshly refreshed, and `git_dirty=false` in the first manifest of the window. Exact commands
and paths go into `P9_WINDOW.md`; the list above is the contract.

# 7. Teach-back questions (combined P7–P9 session after P9)

0. **First, the RPO prediction skipped in P8:** a snapshot finishes at 10:00:00, the incident hits at 10:05:30. What
   RPO do you expect, and what sets it?
1. Batch trial 14 timed out waiting for capacity. Is it in the denominator of H3? In the p95 of H2? Why?
2. Compute nearest-rank p95 for 18 successful durations. Which value is it?
3. A run lost its end event because the collector crashed. What happens to it, and to the sample size?
4. Two of the five pairs ran their optimized arm on On-Demand. What can be claimed about H5, and what triggers pair 6?
5. Why can you not add five more RAG trials after seeing that the p95 is just above the target?
6. Bills for 11/12 are not visible on 12/12. What is in the dataset until they are?
7. H4 passed with a 60-second poll interval. State it in one sentence a reviewer could not call misleading.
8. Which results did not meet their target, and what do they still show?

# 8. P9 completion rule

P9 is complete only when every experiment has its registered number of included official runs, every attempted run is
in the ledger with its bundle and hashes, every exclusion has a registered code and a prior owner decision, all ten
manual baseline sheets exist, every window has a CLEAN immediate and next-day inventory, the analysis has been
reproduced from raw files with a decision for each hypothesis, Bills have been appended and either reconciled or left
`PENDING`, the dataset is frozen and tagged, an independent review has recorded findings and limits, and the owner
reaches `PRACTICED` + `EXPLAINED` for trial accounting and the statistics used. Missing samples or missing cost move the
freeze; they are never filled in.

# 9. Decisions, traceability and tracking

## 9.1. Decisions (D1–D16) — approved by the owner as proposed, 2026-12-10T05:59:55Z

"Freeze" in the Source column means the decision is already locked; it is listed so nothing is decided twice.

| ID | Decision | Proposal | Source |
|---|---|---|---|
| D1 | Window plan | Four windows P9-1 … P9-4 plus P9-R only if triggered; each window built and torn down in one session, under 8 h | freeze §6, A5 L3 |
| D2 | Isolation suite frequency | Once, in P9-1 at the campaign commit | freeze §4–§5 |
| D3 | Harness defect during the campaign | No fix inside `campaign-v1`. The run is kept with its code; the owner decides whether the affected experiment stops and moves to a new campaign version after P9 | freeze §7, EXPERIMENT_PLAN §12.2 |
| D4 | Who does what | Claude: gate, build, queue, evidence, teardown. Owner: approvals, MFA refresh, manual baselines, H6 approvals, Bills. If Claude stops mid-window, the owner runs `down.sh` per `P8_WINDOW_TEARDOWN.md` | pilot practice |
| D5 | Where evidence lives | Redacted bundles and campaign outputs committed per window in an evidence PR (owner merges); raw files in `~/zdr-p8-raw/<RUN_ID>/` outside Git (path fixed in the frozen runner and `down.sh`; the P9 run id keeps windows apart); **one copy of that folder to a second place the owner chooses, the same day** | ver3 §13; THREAT_MODEL §9 |
| D6 | Replacements | At the end of the same window's block, numbered by A5 L2; if they do not fit before freeze-new-create, P9-R carries them (or one more window the owner approves); the sample is never left short | freeze §5, A5 |
| D7 | Looking at results during the campaign | Outcomes are visible; no continue/stop/add decision uses them; `analyze` decisions run only after the exclusion review | EXPERIMENT_PLAN §10 |
| D8 | Bills and dataset freeze | Owner reads Bills on 12/12; freeze on 12/12 with any window not yet visible marked `PENDING`; later readings appended | ver3 §12 cost append |
| D9 | Dataset tag | Annotated `dataset-v1` on the freeze commit, created and pushed on the owner's instruction | ver3 §15.2 |
| D10 | P9 gross cap | **17 USD** for all P9 windows including P9-R and replacements; estimate 12.0 USD (14.6 with P9-R) | freeze §6, A4, A5 |
| D11 | Time of day for batch windows | Fixed in the approved window request before the window and recorded per run; never moved after a capacity error | Spot capacity varies by time |
| D12 | Capacity fallback | Spot NodePool first, then `batch-ondemand` as frozen; a fallback is `ON_DEMAND_FALLBACK`, not relabelled; reserve trigger §15.3 | freeze §2 row 3, §5 |
| D13 | MFA and the queue | Before each trial the queue checks session time left ≥ planned minutes × 60 + 900 s (H1 3, suite 17, RAG manual 15, H2 13, H4 10, H6 18 min); else it stops and asks for a refresh with nothing running. The 50-min batch baseline arm starts only on a fresh session, with a refresh right after its 30-min idle hold. The whole remaining queue is chained before each refresh request | cold memory "MFA and long runs" |
| D14 | Dates | **10/12:** P9-1 (afternoon), P9-2 (evening). **11/12:** P9-3 (morning), P9-4 (afternoon). **12/12:** P9-R if triggered, delayed inventory, Bills, analysis, dataset freeze. Alternative if 10/12 evening is too long: P9-2 on 11/12 morning, P9-3 11/12 afternoon, P9-4 12/12 morning, freeze 12/12 evening or 13/12 | owner 10/12 brief |
| D15 | Window queue script | Operator tooling outside every gate path (in `~/zdr-p8-raw/<RUN_ID>/`, like the pilot `gate-apply.sh`, `up.sh`, `q.sh`), hash recorded per window; it adds no measurement and changes no frozen file | A5 gate read |
| D16 | Review of this SPEC | No separate review before approval: the SPEC restates the freeze and changes no contract. The independent review comes at P9-T6 | project rule since 08/12 |

## 9.2. Traceability

| Source requirement | Covered by |
|---|---|
| ver3 §8.2 minimum runs per metric | §4 table; scenario "Samples are complete" |
| ver3 §8.3 UTC, per-trial fields, no deleted failures, raw CSV/JSONL, script | scenarios 3, 5, 10; P9-T5 |
| ver3 §8.4 cost groups, OpenCost vs billing | P9-T2 includeIdle; P9-T5; COST_LEDGER |
| ver3 §9.6 teardown verification | scenario "Every window ends clean" |
| ver3 §10.1 dataset, script, manifests, failed-trial list | MUST deliverables |
| ver3 §12 P9 and cost append exit criteria | §1, §8 |
| ver3 §15.1 claim states; §15.2 tag | negative boundary 9; D9 |
| EXPERIMENT_PLAN §11, §12, §15.3–15.8 | scenarios 2, 5, 6; D3, D6, D12 |
| Freeze record §1–§7; addendum A1–A6 | §0, §4, §5, §6, D1–D3, D10 |
| DRF-91 (P8-T0 carry: includeIdle) | P9-T2 |
| DRF-26/27/28 (cancelled outlines) | P9-T2 … P9-T5 |

## 9.3. Independent review

Not done for this SPEC (D16). P9-T6 holds the campaign review.

# 10. Plan and cost (from freeze §6 and addendum A5)

## 10.1. Measured cycle times used for planning

| Unit | Planned (min) | Measured in the pilot |
|---|---:|---|
| Gate, apply, platform | 45 | 15 + 14.5–17 + 9–9.5 |
| Labs (parallel with platform, P9-4) | 15 | about 14 |
| Warm-up H1 / H2 | 3 / 13 | 2.9 / 12.5 |
| H1 | 3 | 2.9 |
| H2, pair arm included | 13 | 12.1–12.5 |
| H4 (M3) | 10 | 7.6–9.3 |
| H6 | 18 | 17.3 |
| Suite with control phase | 17 | 11.6 + 5 |
| Manual batch baseline | 50 | 45.7 |
| Manual RAG baseline | 15 | 142–151 s typed (P7); cycle with cleanup not measured |
| `includeIdle` export (P9-1 only) | 5 | — (A3) |
| Teardown `down.sh` | 25 | 24.3 |

## 10.2. Windows and proposed dates (D14)

Times in UTC (Asia/Saigon = UTC+7). Hard end = start + elapsed + about 1.5 h margin. Freeze-new-create: no trial
starts unless its planned minutes + 40 min (teardown 25 + margin 15) fit before the hard end. Teardown reminder at hard
end − 1 h.

| Window | Run id (proposed) | Content | Elapsed | Proposed start → est. end | Hard end | Est. gross |
|---|---|---|---:|---|---|---:|
| P9-1 | `P9-L3-20261210-01` | includeIdle, RAG warm-up, suite, H1 ×20, RAG manual ×5 | 3.9 h | 10/12 07:00Z → 10:55Z | 12:30Z | 1.9 |
| P9-2 | `P9-L3-20261210-02` | batch warm-up, pairs 1–3, H2 n=4–10 | 6.1 h | 10/12 11:15Z → 17:20Z | 18:45Z | 3.3 |
| P9-3 | `P9-L3-20261211-01` | batch warm-up, pairs 4–5, H2 n=13–20 | 5.2 h | 11/12 01:30Z → 06:45Z | 08:15Z | 2.8 |
| P9-4 | `P9-L3-20261211-02` | both labs, H4 smoke, H4 ×20, H6 ×5 | 6.4 h | 11/12 07:00Z → 13:25Z | 14:55Z | 4.0 |
| P9-R | `P9-L3-20261212-01` | batch warm-up, reserve pairs 6–8 (if triggered) | up to 4.5 h | 12/12 morning | start + 6 h | up to 2.6 |
| **Total** | | | **21.6 h (26.1 h with P9-R)** | | | **12.0 (14.6 with P9-R)** |

The dates are a target, not an authority: each window needs its own approval, and a window that does not start by its
proposed time moves; no trial is dropped to catch up (negative boundary 13).

## 10.3. Cost and envelope

Rates (freeze §6): stack about 0.5 USD/h (0.6 with both labs); baseline arm 0.064 USD; H2 Spot arm about 0.007 USD;
H6 restore a few cents. Bills 10/12 for the two pilot windows: 2.17 USD gross against a 2.8 USD estimate (A4), so the
plan is on the safe side.

- Envelope left after P8: about 76 USD (A4). Cap D10 17 USD → about 59 USD for P10–P11.
- By ver3 §11 category (estimates from the 10/12 Bills; Bills give services, not categories): EC2 (system and batch
  nodes, category 25 USD) about 14.3 used, P9 adds about 5.5 → about 20; EKS (25) about 8.5 used, P9 adds about 2.6 →
  about 11; RDS (15) about 1.3 used, P9 small; network/logs (10) about 2 used. The GPU trial category (15) is unused
  (CPU substitute). See risk §11.6.

# 11. Open risks

1. **First EKS runs inside the campaign** (A6): suite fix F1/F4, the `baseline_manual rag` runner, the F5 H4 observer.
   A harness failure costs that run; its fix is a new campaign version (D3). The warm-ups and the H4 smoke reduce, not
   remove, this risk.
2. **Spot capacity in the batch windows.** Capacity errors are included H2/H3 failures; fallbacks trigger reserve pairs.
   If pairs 1–8 leave fewer than five `SPOT` pairs, H5 is `INCONCLUSIVE` (§15.3).
3. **Long days.** 10/12 has about 10 h of windows ending after midnight Saigon; 11/12 about 11.6 h. Fatigue causes
   protocol violations (a lost run and a replacement). D14 alternative spreads it to 12/12.
4. **Owner away = no MFA refresh.** Before leaving, queue only trials that fit the remaining session (D13); never leave
   with a window up and no teardown owner present.
5. **Claude usage running out mid-window.** The owner runs `down.sh` alone (D4); the request names this.
6. **EC2 category tight for P10–P11.** After P9 about 5 USD remains in the EC2 category; demo windows in P10–P11 may need
   the reserve category or a reallocation from the unused GPU category, which is an owner decision at P10.
7. **Billing lag.** Bills on 12/12 may not show 11/12 in full; that window is `PENDING` at the freeze and appended later.
8. **Evidence loss.** One machine holds the raw files; D5 asks for a second copy the same day.
9. **A cluster per window.** H1 runs in one window, H2 across two clusters; the window is recorded per run and results
   are also shown per window.
10. **Operator effect.** Ten manual runs by one person get faster with practice; report the sequence, not only the mean.
11. **Broad Terraform role** (A10): a stated limit.

# 12. Sources and dated facts

| # | Fact | Source | Checked | Status |
|---|---|---|---|---|
| S1 | Samples, timeouts, targets, codes, pair mapping, order | freeze record §4–§5, A5 | 10/12 | `FROZEN` (`campaign-v1.1`) |
| S2 | Definitions and rules | EXPERIMENT_PLAN 0.3.0 | 10/12 | `APPROVED_CONTRACT` |
| S3 | Cycle times | freeze §6 from the 09/12 pilot | 09/12 | `MEASURED` (manual RAG cycle planned, not measured) |
| S4 | Stack rate and window estimates | freeze §6; Bills 10/12 (A4) | 10/12 | `ESTIMATE`, checked against one Bills difference |
| S5 | Envelope left about 76 USD | A4 | 10/12 | `BILLS_READ` by the owner |
| S6 | EKS 1.35 standard support until 2027-03-27 | `describe-cluster-versions` (P2 evidence) | 2026-10-31 | `API_READ` (A7) |
| S7 | Spot prices | read per run by `cost_calc.py` | per run | recorded in each H5 arm |
