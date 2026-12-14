# DRF-101 (P8-T5): P8 acceptance audit (10/12/2026)

> **TL;DR**
> - **Scenarios:** SPEC-P8 §4 on EKS, all 12 met. Two are met with recorded limits:
>   - the pilot bundle was not complete for every experiment (owner accepted the gaps, addendum A6);
>   - the drift lab group's "attached to nothing" comes from the manifest, not from an EKS count.
> - **Drift:** M3 was corrected in 5 timed dry trials, median 10.8 s, range 10.6–57.8 s, no loop. M1 (a rule added
>   outside Git) is **not corrected**; this is the ownership limit in ADR-0010.
> - **Recovery:** 2 dry recoveries PASS. RTO 350.1 and 374.5 s; RPO 330.1 and 202.2 s. The negatives and the wrong-SG
>   path were refused. The owner ran the runbook.
> - **Freeze:** `campaign-v1` on `648ce39`, approved 09/12 15:15:38Z. Addendum tag `campaign-v1.1` on `6956854`
>   (A1–A4). A5–A6 add documents only.
> - **Cost:** P8 about 4.6–6.6 USD, under the 8 USD cap. The idle overrun 05–07/12, about 13–15 USD, is a separate line.
>   Every window: inventory CLEAN.
> - **Independent review:** done (2 HIGH, 5 MEDIUM, 8 LOW), every finding answered.
> - **Conclusion:** P8 is **technically passed**. One item remains: the owner teach-back (§7, with the RPO
>   prediction). Until then the learning condition of SPEC-P8 §8 is not met, and P8 is not "complete" in the §8 sense.
>   Per ver3 §12, P9 may start, because every freeze precondition is met or accepted. The teach-back does not block a
>   window.
> - **Update 14/12:** the teach-back ran on 14/12 in the combined P7–P9 session (`docs/evidence/p9/P9-T6_TEACHBACK_P7-P9_20261214.md`, PR #162). The owner
>   reached `PRACTICED` + `EXPLAINED` for all three areas, so **P8 is complete** under SPEC-P8 §8.

- **SPEC:** `.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md` §1, §4, §5 P8-T5, §7, §8.
- **Written by:** Claude (Opus 5.5), the implementing session. This file is **not** the independent review; that is
  `P8-T5_INDEPENDENT_REVIEW_20261210.md`.
- **Redaction:** no account ID, ARN, IP, endpoint, node name, queue URL, RDS host or resource ID. Raw output stays
  under `~/zdr-p8-raw/` outside Git.
- **Dry runs only:** every P8 run is a dry run (`official=false`). No figure here is an H4, H5 or H6 result.

## 1. P8 completion rule (SPEC-P8 §8)

| Condition | Status | Evidence |
|---|---|---|
| Drift scenario has L3 evidence from independent runs | **met**: spike M1/M2/M3, 5 timed M3 dry trials + 1 make-up, 1 M1 trial, 1 negative | `P8-T1_DRIFT_SPIKE_20261207.md`, `P8-T2_DRIFT_LAB_20261207.md` |
| Recovery scenario has L3 evidence from independent runs | **met**: 2 dry recoveries PASS, negatives, deliberately failed path | `P8-T3_RECOVERY_20261207.md` |
| Drift mechanism and limits in an accepted ADR | **met**: ADR-0010 `ACCEPTED` (H4 = M3, `--poll` 60 s, M1 not corrected) | `.agent/adr/ADR-0010_P8_SECURITY_GROUP_DRIFT_MECHANISM.md` |
| Recovery runbook executed by the owner | **met**: the owner ran each trial in their own terminal (two typed approvals each) | `P8-T3_RECOVERY_20261207.md`; `docs/runbooks/P8_RDS_RECOVERY.md` |
| Harness produced a complete bundle for every experiment in the pilot | **met with accepted gaps**: complete bundles for H1, H2, H4, H6 and the H5 pair arms. Suite bundle quarantined (F4, fixed in PR #139); `BASELINE_RAG_MANUAL` not run through the runner on EKS; F1–F5 fixes not run on EKS. Owner accepted these as a recorded deviation at 2026-12-10T05:42:34Z ("Chấp nhận (Recommended)") | `P8-T4.2_PILOT_20261209.md`, `P8-T4.2_PILOT_BASELINE_20261209.md`, addendum A6 |
| Cycle times measured | **met** | freeze record §6; `P8-T4.2_PILOT_20261209.md` |
| Every EXPERIMENT_PLAN §2 precondition met | **met**: freeze record §2, eight rows; gate read widened in A5 | `docs/experiments/FREEZE_RECORD_campaign-v1.md` §2 |
| Freeze record approved and tagged | **met**: approved 09/12 15:15:38Z ("Duyệt, push PR"); `campaign-v1` → `648ce39`; `campaign-v1.1` → `6956854` | freeze record; addendum |
| Teardown and delayed inventory clean | **met**: every window CLEAN at teardown and again on a later day | §5 below |
| Independent review recorded findings and limits | **met**: separate Claude session, 15 findings, all answered (PR #143) | `P8-T5_INDEPENDENT_REVIEW_20261210.md` |
| Owner `PRACTICED` + `EXPLAINED` for reconciliation ownership, snapshot restore, RTO/RPO | **met** (updated 14/12): `PRACTICED` from the windows, the recovery runbook and the manual baseline arm; `EXPLAINED` from the 14/12 teach-back, with snapshot restore passed in the same-day recheck; the owner accepted it by merging PR #162 | §8 below; `docs/evidence/p9/P9-T6_TEACHBACK_P7-P9_20261214.md` §2, §5, §6 |

## 2. Acceptance scenarios (SPEC-P8 §4)

| # | Scenario | Status | Evidence |
|---|---|---|---|
| 1 | The drift target is isolated and owned | **met with a limit** | The lab group is declared "attached to nothing" (`gitops/drift-lab/lab/security-group.yaml`, D3); no ENI count of the group was recorded on EKS. `drift_iam_check` PASS at the 07/12 gate. CloudTrail shows every mutation from the injector role and every correction from the provider role (spike, 8 calls, no others). The injector was denied on the cluster SG (trial 10, `UnauthorizedOperation`) |
| 2 | A registered mutation is detected and remediated | **met** | M3 ×5 timed: `UpdatedExternalResource` events 2.0–49.7 s after t0, back to the declared state in 10.6–57.8 s, within the 600 s stop; times and sources recorded (`P8-T2_DRIFT_LAB_20261207.md`) |
| 3 | Remediation is clean | **met** | Same rule ID after M3 (in-place update); 0 repeat corrections in a 300 s watch on every trial |
| 4 | What the controller does not repair is reported | **met** | M1 `NOT_CORRECTED` (spike and trial 09), recorded as a limitation, not a pass (ADR-0010, EXPERIMENT_PLAN 0.3.0 §15.1 (a)) |
| 5 | Recovery preconditions are proven | **met** | Snapshot `available` before the incident in both trials (277 s and 157 s); sentinel ledger recorded; the shared RAG database not in the plan (`P8-T3_RECOVERY_20261207.md`) |
| 6 | The workflow refuses the wrong target | **met** | `recover.sh negative`: IAM denies `delete-db-instance` and `create-db-snapshot` on the shared database; the workflow refuses its name |
| 7 | The SQL incident cannot reach another database | **met (L2)** | Docker rehearsal: correct name and tag, another database's endpoint → stopped before `DROP`, with and without the recovery login, other data unchanged (`P8-T3_LOCAL_20261203.md`). Not repeated on EKS; the owner accepted Docker for the rehearsal on 10/12 (SPEC-P8 P8-T3.1 box) |
| 8 | A controlled incident is recovered | **met** | Both trials: app reports the restored-only nonce 4.6 s / 5.0 s after the secret switch, no redeploy; restored rows a prefix of the ledger, chain valid; RTO and RPO from the events; checksum FAIL path covered by `test_checksum_fail_fails_the_trial_even_after_the_nonce` |
| 9 | A failed recovery is a result | **met** | `WRONG_SG=1` trial 003: config check `differs: security groups`, stopped before the switch, cleanup ran |
| 10 | Recovery leaves nothing behind | **met** | Trial cleanup in each trial; `recovery-lab.sh teardown` 07:31Z; `terraform destroy` 110; inventory CLEAN 07:54:37Z and delayed 08/12 |
| 11 | The harness produces a complete, reproducible bundle | **met with accepted gaps** | Bundles with manifest, events, inventories, acceptance, redacted logs, cost and hashes; `trial.py analyze` rebuilt the pair table from 12 raw bundles; `test_synthetic_never_counts`; gaps as in §1 (A6) |
| 12 | The campaign can be frozen | **met** | Freeze record names contract 0.3.0, commit, definitions, run plan, pair mapping, digests, evidence paths, analysis version; annotated tags `campaign-v1` and `campaign-v1.1` |

## 3. MUST deliverables (SPEC-P8 §1)

| Deliverable | Where |
|---|---|
| SPEC-P8 approved, D1–D18 resolved | SPEC §9.1 (D14 deferred by the owner 08/12: broad role kept, stated limit) |
| Drift ADR | ADR-0010 `ACCEPTED` |
| Recovery ADR | ADR-0011 `ACCEPTED` |
| Drift lab | `infra/terraform/modules/drift-lab/`, `gitops/drift-lab/`, `experiments/drift/` |
| Recovery lab | `infra/terraform` recovery module, `experiments/recovery/`, recovery app manifests |
| Runbooks | `docs/runbooks/P8_SG_DRIFT.md`, `docs/runbooks/P8_RDS_RECOVERY.md` |
| Harness | `experiments/run_trial.sh`, `experiments/lib/trial.py`, cost and timeline scripts; tests 40/40 offline, 134 pytest, drift offline PASS |
| Pilot evidence, cycle times, P9 plan and estimate | `P8-T4.2_PILOT_20261209.md`, `P8-T4.2_PILOT_BASELINE_20261209.md`, freeze record §5–§6, addendum A5 |
| EXPERIMENT_PLAN 0.3.0 | approved: (c)–(i) before the windows, (a)–(b) on 07/12 05:00:13Z ("Duyệt M3, poll 60 s") |
| Freeze record and tag | `FREEZE_RECORD_campaign-v1.md`, addendum A1–A6, tags `campaign-v1`, `campaign-v1.1` |

## 4. Negative boundaries kept (SPEC-P8 §1)

| Boundary | How it was kept |
|---|---|
| 1. No mixed trial | Drift and recovery ran as separate trials; no double incident was run |
| 2–3. Only the lab group; nothing opened to the Internet | Injector IAM limited to lab-tagged groups; cluster SG mutation denied; injected sources in 192.168.0.0/16 |
| 4. No recovery action on the shared RAG database | IAM denies and name refusal (scenario 6); SQL identity guard (scenario 7) |
| 5. No incident before snapshot `available` | Both trials (scenario 5) |
| 6. A restore is not a recovery | PASS needs checksum and app reconnect (scenario 8) |
| 7. No claim of full automation | Two typed approvals per recovery; approval wait reported inside RTO (`approval_wait_in_rto_s`) |
| 8. No RTO/RPO target | None set; times called smoke |
| 9–10. No change after a pilot result; no promotion | Pilot runs `official=false`; changes before freeze went through findings F1–F5 with tests; A1–A6 change no metric, timeout, rule or sample |
| 11. No RDS/IAM providers | Only `provider-aws-ec2` pinned by digest |
| 12. Nothing kept after a window | Inventory CLEAN after every window, delayed reads CLEAN |
| 13. No freeze with an open precondition | Gaps accepted explicitly (A6); review findings answered before this audit |
| 14. Every AWS window approved | The 07/12 and 09/12 approvals and caps are quoted in their evidence; the 05/12 approval is not quoted in a P8 evidence file |

Not kept, recorded: window `P8-L3-20261205-01` was left running about 48 h (§5). Boundary 14 asks for a stop time and
a teardown owner; both existed, and the teardown did not happen. This led to the lessons and to `down.sh`.

## 5. Windows, teardown and cost

| Window | Work | Teardown and inventory | Delayed inventory | Cost (gross, USD) |
|---|---|---|---|---|
| `P8-L3-20261205-01` (05/12) | base apply only; then left running until 07/12 | `terraform destroy` 96, CLEAN 07/12 03:31Z | covered by 08/12 read | intended part about 1–2 (P8 cap); idle overrun about 13–15, separate line |
| `P8-L3-20261207-01` (07/12) | P8-T0, spike, drift lab, recovery lab | 110 destroyed, CLEAN 07:54:37Z | CLEAN 08/12 08:53:56Z | about 1.4–2.4 (estimate) |
| `P8-L3-20261209-01` (09/12) | pilot: H1, H2, H4, H6, suite, pair arm | 110 destroyed (both labs), CLEAN 07:56:50Z | CLEAN 10/12 04:38:29Z | 2.17 for both 09/12 windows (Bills by difference) |
| `P8-L3-20261209-02` (09/12) | pilot: manual batch baseline arm | 96 destroyed, CLEAN 15:12:20Z | CLEAN 10/12 04:40:14Z | (in the 2.17 above) |

- December Bills 10/12: 21.19 USD credits, net 0.00.
- P8 total against its 8 USD cap: about 4.6–6.6 USD.
- Project to date: about 23.6 of 100 USD; about 76 USD left.
- Sources: `docs/finops/COST_LEDGER.md` §5, `P8_L3_WINDOW_20261207.md`, addendum A4.
- The incident figures are remainder estimates, not bounds (review M3).
- No Cost Explorer API was used.

## 6. Independent review

A separate Claude session reviewed tag `campaign-v1.1` on 10/12 and reported 2 HIGH, 5 MEDIUM and 8 LOW findings
(`P8-T5_INDEPENDENT_REVIEW_20261210.md`). Every finding is answered in PR #143. It re-ran the offline tests:
- `down_offline` 25/25;
- `cleanup_guard` PASS;
- `run_trial_offline` 40/40;
- pytest 134;
- drift offline PASS.

Earlier reviews: Codex reviewed SPEC-P8 in three rounds (approved round 3, `P8_CODEX_REVIEW_SPEC_20261202.md`) and PR #126
(EXPERIMENT_PLAN 0.3.0 (c)–(i), ADR-0010, ADR-0011; `P8-T1_CODEX_REVIEW_20261202.md`). Since 08/12 there is no Codex review; reviews are done by a separate
Claude session (project rule).

## 7. Limits (go to the report)

1. **M1 not corrected.** The per-rule provider owns only the rules it declared. H4 measures M3 only. A rule added
   outside Git stays (ADR-0010).
2. **H4 depends on the poll interval.** With `--poll` 60 s, time to correction is mostly the wait for the next poll
   (SPEC-P8 §10).
3. **Recovery needs a human twice.** It is not full automation, and RTO includes the approval-2 wait.
4. **RPO is set by when the snapshot was taken,** not by the restore.
5. **D14 broad role.** The campaign runs on the broad Terraform role. R1 least privilege moves to the limits and to
   "Hướng phát triển".
6. **Pilot gaps accepted (A6).** The first P9 runs of the suite, the RAG baseline and the F1–F5 paths are their first
   EKS runs.
7. **`git_dirty` does not see `tests/` or `docs/runbooks/`.** A `git status` check at the gate covers this (A5).
8. **Bills cannot split by window or by day.** Per-window figures other than 09/12 are estimates.
9. **The `ExpiresAt` tag is passive.** The 05–07/12 incident shows it. A TTL reaper outside the cluster goes to
   "Hướng phát triển".
10. **Scenario 7 was proven in a Docker rehearsal only, and scenario 1's isolation by the manifest only.**

## 8. Learning and teach-back (SPEC-P8 §7)

**Update 14/12: done.** The eight SPEC-P8 §7 questions ran in the combined P7–P9 session, after the RPO prediction (SPEC-P9 question 0). Verbatim answers and results: `docs/evidence/p9/P9-T6_TEACHBACK_P7-P9_20261214.md` §1 (question 0), §2 (P8) and §6 (recheck without hints).

- Reconciliation ownership (questions 1 and 3): passed; question 3 after one follow-up.
- RTO/RPO (SPEC-P9 question 0, question 4): passed. Question 2 (48 s against 6 s) passed on a follow-up, through an analogy.
- Snapshot restore (questions 5 and 6): partial on the first pass (question 5 only from a list, question 6 part 2 not answered); both passed in the same-day recheck.
- Questions 7 and 8: passed.
- Status: `PRACTICED` + `EXPLAINED` for reconciliation ownership, snapshot restore and RTO/RPO. The owner accepted it by merging PR #162.

10/12 notes (kept as history):

- **Practiced by the owner:**
  - ran every window gate and teardown;
  - ran the recovery runbook four times on EKS with typed approvals (07/12: two PASS and the failed path; 09/12: the
    pilot H6 trial);
  - ran the manual batch baseline arm (24 interactions);
  - approved the H4 mutation and poll after seeing the spike;
  - read Bills.
- **Not yet explained by the owner:** the eight teach-back questions of SPEC-P8 §7. The RPO prediction skipped on
  07/12 (verbatim "tạm thời không hỏi câu dự đoán gì cả") moves here, before question 4 is asked.
- **Learning status:** `PRACTICED` for reconciliation ownership, snapshot restore and RTO/RPO; `EXPLAINED` only after
  the owner's own answers. Claude does not fill these in.

## 9. Remaining

| Item | Who | Blocks |
|---|---|---|
| ~~Teach-back §7 (8 questions, RPO prediction first)~~ | owner | **done 14/12** (§8) |
| ~~`export_metrics.sh` `includeIdle=true`~~ | Claude, at the start of P9-1 (A3) | **done 10/12** (`docs/evidence/p9/P9-T2_WINDOW_20261210.md`); DRF-91 Done |
| ~~P9 phase gate: SPEC-P9 and Linear split~~ | owner approves, Claude splits | **done** (SPEC-P9 approved 10/12; P9 complete 14/12) |
