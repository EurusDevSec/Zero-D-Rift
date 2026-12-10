# P8-T5 (DRF-101) independent review — campaign-v1 / campaign-v1.1

Reviewer: separate Claude session (worktree `p8-t5-review-9cd4af`), did not write any of the reviewed work.
Date: 2026-12-10. Tree reviewed: tag `campaign-v1.1` → `6956854` (= `origin/main`, merge of PR #142); tag
`campaign-v1` → `648ce39`. Both tags are annotated. Read only: no AWS, kubectl or terraform call, no repo edit,
no commit, push, Linear or GitHub write. Owner answers were not invented; where an owner act is claimed, it is
listed under "could not verify".

## Verdict

| Scope | Verdict |
|---|---|
| 1. Freeze record vs code | **PASS with findings**: §1 blobs, §3 pins, §4 table, §5 tenants/arm order and §6 arithmetic all match the code and the contract. Findings H1 (gate diff misses measured code), M1 (reserve trial numbers reuse H2 numbers), M2 (baseline runbooks not frozen), L1–L3 |
| 2. Addendum A1–A4 | **PASS**: diff is guard lines, tests and comments only; blob `0f50330d54e3` confirmed; tests re-run green; mutation check reproduced; A4 arithmetic exact. Nits L4 |
| 3. P8 evidence + P7 audit | **PASS with findings**: cost figures consistent across files (15.2–15.6 / 5.2–6.6 / 21.19 / ~76), but the incident figure is called an upper bound by inverted reasoning (M3); P7 audit §7 still `PENDING` (M4); stale lines (L5–L7) |
| 4. SPEC-P8 boxes | **Findings**: one ticked box has no evidence for part of its text ("ledger updated", H2); completion rule §8 needs an explicit treatment of the pilot gaps (M5) |
| 5. Secret hygiene | **PASS**: no account ID, ARN, IP, endpoint, node name, queue URL, RDS host or resource ID in the reviewed files (only Git SHAs, public AWS doc/pricing URLs, and the lab test CIDR) |

Findings: **HIGH 2, MEDIUM 5, LOW 8**. None blocks a P9 window by itself if H1 is fixed before the first
P9 gate; H2 and M3–M5 are paperwork for the acceptance audit.

## Tests re-run (offline, this session)

| Command (at `campaign-v1.1`) | Result |
|---|---|
| `bash infra/p8-window/tests/down_offline.sh` | **25 passed, 0 failed** (matches A1 "25/25") |
| `bash infra/p4-window/tests/cleanup_guard.sh` | **RESULT: PASS** |
| Mutation: campaign-v1 `down.sh` under the new test | 24 passed, **1 failed** ("P9 window id") — test catches the old regex |
| Mutation: `window.sh` regex set back to `P[4-8]` (archive copy in scratchpad) | **RESULT: FAIL** on the P9 case — test catches it |
| A2 claim: campaign-v1 `cleanup_guard.sh` against campaign-v1 `window.sh` | **RESULT: FAIL** (P8 case) — the stale expectation was real |
| `bash tests/experiments/run_trial_offline.sh` | **40 passed, 0 failed** (matches freeze §1 "40/40") |
| `python -I -m pytest -q tests/experiments` | **134 passed**, 27 subtests (matches freeze §1 "134 passed") |
| `python -I -m pytest -q tests/experiments infra/p4-window/tests` | 154 passed, 27 subtests |
| `bash tests/experiments/drift_scripts_offline.sh` | **RESULT: PASS** (matches freeze §1 "drift offline PASS") |

Working tree clean after all runs (`git status --short` empty).

Scratch copies were made with `git archive` in the session scratchpad and deleted afterwards.

## Findings

### HIGH

**H1. The P9 gate diff does not cover all measured code.**
`docs/experiments/FREEZE_RECORD_campaign-v1.md:22-23` (and addendum `FREEZE_RECORD_campaign-v1_ADDENDUM.md:42`, which
reuses "`git diff campaign-v1.1 HEAD -- …`").
Evidence: the gate path list is `infra gitops/platform workloads experiments/lib experiments/run_trial.sh
experiments/profiles docs/experiments/EXPERIMENT_PLAN.md`. `experiments/run_trial.sh` also runs, on measured paths:
`experiments/drift/observe.sh` and `mutate.sh` (H4, the F5 observer; `run_trial.sh:581,585`),
`experiments/recovery/recover.sh` (H6; `:622`), `tests/isolation/run.sh` (suite; `:654`), `gitops/tests/batch-suite.sh`
(`:166`), `gitops/check.sh` (`:210`), and the drift lab objects in `gitops/drift-lab/`. None is in the list. `trial.py`
does not compare `commit_sha` across manifests (`WRONG_ARTIFACT_VERSION` is only in the code set,
`trial.py:38`), so the gate read is the only freeze enforcement. A committed change to `observe.sh` or
`tests/isolation/run.sh` between two P9 windows would pass the gate. Also `run_trial.sh:107` (`git_dirty`) covers
`infra gitops workloads experiments` but not `tests/`, so an uncommitted edit of `tests/isolation/run.sh` gives
`git_dirty=false`.
State today: nothing in those paths changed between `campaign-v1` and `campaign-v1.1` (checked with `git diff --stat`),
so the frozen content is intact; the gap is in the check for later windows.
Fix (document only, no code change needed): in a new addendum item (A5), widen the gate read to
`git diff campaign-v1.1 HEAD -- infra gitops ':!gitops/requests' workloads experiments ':!experiments/runs' tests
docs/experiments/EXPERIMENT_PLAN.md docs/runbooks/BASELINE_*` and say it must be empty. Optionally (code change, would
need campaign-v1.2) add `tests` to the `git_dirty` path list; otherwise record the `git_dirty` gap as a stated limit.

**H2. SPEC-P8 P8-T5 box "ledger updated" is ticked, but the cost ledger was not updated.**
`.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:507-511`.
Evidence: `docs/finops/COST_LEDGER.md` (status "LIVE (append only)") was last changed in `049efaa` on 28/11
(`git log -- docs/finops/COST_LEDGER.md`). It has no row for P7 02/12, the 05/12 window and idle incident, 07/12, or
the two 09/12 windows; its last row (`COST_LEDGER.md:43`, "P7 + P8 29/11 (joint) … PENDING") is a window that did not
take place. The box's closing note cites inventory and Bills only. P7 audit §7 also still names "thêm dòng P7 vào
`COST_LEDGER.md`" as open.
Fix: append the December rows to `COST_LEDGER.md` (P7 02/12 computed 1.435; P8 05/12 intended 1–2; incident remainder,
separate line; 07/12 2.0–2.4 estimate; 09/12 Bills 2.17; Bills 08/12 19.02 and 10/12 21.19), close the 29/11 row as
"did not take place", then keep the tick; or untick until done.

### MEDIUM

**M1. Reserve pairs reuse H2 trial numbers 6, 7, 8.**
`FREEZE_RECORD_campaign-v1.md:99-101` vs `experiments/run_trial.sh:454` ("a reserve arm takes a number no H2 trial
uses").
Evidence: pairs 6–8 are `H5_RESERVE_OPTIMIZED n=6/7/8`; H2 n=6–8 run in P9-2 (`:87`). With the same N the runner reuses
the request name `h2-006`, the bucket `zero-drift-batch-tenant-b-h2-006` and the run id suffix `-006`
(`run_trial.sh:56,337-338`). Analysis keys on full run id and pair id, so `trial.py` is not broken, but the plan
contradicts the runner's stated rule, and the same S3 bucket name is created again in another window.
Fix (plan change before the first official trial, addendum A5, no code change): give reserve arms numbers no H2 trial
and no replacement uses, with the parity that gives the §15.6 tenant, e.g. pair 6 → n=96 (tenant-b), pair 7 → n=97
(tenant-a), pair 8 → n=98 (tenant-b).

**M2. The manual baseline runbooks are not frozen.**
`FREEZE_RECORD_campaign-v1.md:7-24`.
Evidence: `docs/runbooks/BASELINE_BATCH_MANUAL.md`, `BASELINE_RAG_MANUAL.md` and `BASELINE_INTERACTION_SHEET.md`
define what the owner types in the baseline arms; interaction counts and the H5 baseline arm are measured outcomes
(EXPERIMENT_PLAN §5, §12.2 "experiment/profile/config"). They have no blob in §1 and are outside both the gate diff
and `git_dirty`.
Fix: in A5 list their blobs at `campaign-v1.1` and add them to the gate read (see H1).

**M3. The incident figure is called an upper bound by inverted reasoning.**
`docs/evidence/p8/P8_L3_WINDOW_20261207.md:111-115` ("≤ … It is an upper bound … P7's 1.435 is itself an upper
bound"), repeated at `:129` ("at most about 15.2–15.6") and `:134`, and in `P8-T4.2_PILOT_BASELINE_20261209.md:138`.
Evidence: incident = 21.19 − 2.17 − P7 − W07 − other. Subtracting an **over**-estimate of P7 or W07 makes the result
**smaller** than the truth, so the remainder is not an upper bound. W07 (2.0–2.4) uses the P7 runbook planning rate
0.45 USD/h (`docs/runbooks/P7_L3_WINDOW.md` §7), while the measured P7 rate for the same stack shape is 0.34 USD/h
(SPEC-P8 §11, `:661-663`); addendum A4 itself says the 0.5 USD/h rate is "if anything, high". With 0.34 USD/h × 4.2 h ≈
1.45 for 07/12, the remainder is about 21.19 − 2.17 − 1.44 − 1.45 ≈ 16.1 USD. In the other direction P7's 1.435
excludes logging/other (P7 audit TL;DR "chưa gồm log"; SPEC-P8 §11 "the total is not a bound"). The 21.19 total is a
reading; only the split is uncertain.
Fix: call it a remainder estimate, "about 15–16 USD (remainder, not a bound)", and give the overrun line as about
13–15 USD; P8 total then about 4.6–6.6, still under the 8 USD cap. No conclusion changes. Update owner memory wording
"≤ ~15 USD" accordingly.

**M4. P7 audit §7 and TL;DR still show inventory and Bills as `PENDING`.**
`docs/evidence/p7/P7_ACCEPTANCE_AUDIT_20261202.md:5` ("Bills `PENDING` tới 03/12"), `:13`, `:29`, `:104-110`.
Evidence: delayed inventory of `P7-L3-20261202-01` is recorded CLEAN in `docs/evidence/p8/P8-T2_LOCAL_20261202.md:90`;
December Bills were read 08/12 (19.02) and 10/12 (21.19) (`P8_L3_WINDOW_20261207.md`, addendum A4). The 10/12 edit
updated scenario 1 only.
Fix: §7: cite P8-T2_LOCAL line for the delayed inventory; state that Bills cannot split P7 out of the December month
(credits 21.19, net 0), so `billed_*` stays a December total and 1.435 computed stays the P7 figure; then update the
§1 rows and conclusion.

**M5. SPEC-P8 §8 completion rule vs the pilot gaps needs an explicit decision in the audit.**
`.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:544-553` ("the harness has produced a complete bundle for
every experiment in the pilot … every precondition of EXPERIMENT_PLAN §2 is met … If a precondition is missing, the
freeze moves").
Evidence: the pilot suite bundle was quarantined (F4, `P8-T4.2_PILOT_20261209.md:58`); `BASELINE_RAG_MANUAL` never ran
through the runner on EKS; F1–F5 fixes have not run on EKS (`FREEZE_RECORD_campaign-v1.md:35`, §7). The freeze record
carries these as risks, and the owner approved it, but no text says that the owner accepted them as a deviation from
§8.
Fix: the acceptance audit states each gap, the mitigation in the run plan (warm-ups, the declared H4 smoke, the first
suite/RAG baseline being the first EKS run), and quotes the owner decision that accepts them; if there is none, ask
the owner.

### LOW

**L1.** `FREEZE_RECORD_campaign-v1.md:78-82`: EXPERIMENT_PLAN §12.2, §15.3, §15.6, §15.8 ask for planned **run IDs**;
the record lists trial numbers, because run ids carry a start timestamp. Reasonable, but say so in one sentence.
Warm-ups have no declared N either (a warm-up `h1 1` would share the `-001` suffix with official H1 n=1).
Fix: A5 states "run id = `zdr-<exp>-<start UTC>-<NNN>`, NNN from this table; warm-ups use N=0" (or another unused N).

**L2.** `FREEZE_RECORD_campaign-v1.md:81` and `:84-90`: a replacement "takes the slot's tenant", but the runner sets the
tenant from N parity only (`run_trial.sh:60`). A replacement number must therefore have the parity of the slot.
Fix: one sentence in A5 ("replacement N = next unused number of the same parity, from 21 up").

**L3.** `FREEZE_RECORD_campaign-v1.md:90,133`: P9-R has no batch warm-up, though §5 says every window starts with one
warm-up per blueprint it measures (EXPERIMENT_PLAN §15.8). Adds about 13 min and 0.1 USD; P9-R still under 8 h.
Fix: add it to the P9-R row in A5.

**L4.** Stale comments next to the changed guards: `infra/p4-window/window.sh:33-34` ("the P4 to P7 prefixes are
valid") and `infra/p4-window/tests/cleanup_guard.sh:8` ("P8 or L2 ids stop") now contradict the code. Comment-only;
fix at the next material version, not now (would change a frozen blob).

**L5.** `docs/evidence/p8/P8-T0_EKS_20261207.md:17-18`: still says the P7 audit is "not yet updated" and the
`includeIdle` export "moves to the pilot window"; both are superseded (P7 audit updated 10/12; export moved to P9-1 by
addendum A3). Fix: add a dated "update 10/12" line.

**L6.** `docs/evidence/p8/P8_L3_WINDOW_20261207.md:32` gives the final inventory at 07:54:37 and `:56` at 07:53Z.
Fix: one time, from the raw output.

**L7.** `docs/evidence/p8/P8-T1_DRIFT_SPIKE_20261207.md:6`: `192.168.250.0/24` is called "a documentation-only
range"; it is RFC 1918 private space (documentation ranges are RFC 5737: 192.0.2.0/24, 198.51.100.0/24,
203.0.113.0/24). Not a leak. Fix the wording ("a private range not used by the VPC").

**L8.** `.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:19` ("Candidate of 02/12"), D17 `:579` (windows
03/12, 04/12, 05/12), §11 `:671-674` (plan 5.8 USD), A16 `:144`: plan-era text that no longer matches what ran
(05/12 incident, 07/12, 09/12 ×2). Fix: a dated "actual" note under D17 and §11, citing the evidence files, so the
audit does not have to explain the difference.

## Checks that passed (what was compared)

- §1: blobs at `campaign-v1` match exactly: `run_trial.sh` `da4993621016`, `trial.py` `098276fff331`, `cost_calc.py`
  `982a2d85ff48`, `collect_timeline.sh` `2a55d41b2a1f`, `down.sh` `c0322b892872`, profile `70cf630cca30`
  (`LOCKED_20261128`). `campaign-v1` = `f1b1f1f` + documents only (`git diff --stat f1b1f1f campaign-v1`: 6 doc files).
  EXPERIMENT_PLAN last changed `c5ebd53` (07/12), blob `e1ac31f9163d` at both tags, `contract_version: 0.3.0`.
  The freeze record is byte-identical at both tags.
- §2 #3: `azs` default `us-east-1a/b` (`infra/terraform/variables.tf:37`); NodePool zones and types
  `m6i.large, m5.large, c6i.large` (`gitops/platform/batch/nodepools.yaml:42,45,85,88`); #4: skew > 2 s aborts with
  `CLOCK_SKEW_OUT_OF_BOUND` (`run_trial.sh:102`); #1: `commit_sha` and `git_dirty` written (`run_trial.sh:105-112`).
- §3: Terraform `= 1.16.4`, aws `6.67.0` (versions.tf, lock file); EKS 1.35 validated; AMI alias `al2023@v20261026`;
  chart versions 2.4.3, 0.9.4, 3.10.0, 2.21.1, 1.15.3, 30.0.1, 2.5.35 in `gitops/platform/apps`; provider digests in
  `gitops/platform/providers/providers.yaml`, `gitops/drift-lab/provider/provider.yaml`, `gitops/check.sh:70-73`;
  workload digests in the RGDs; recovery image in `recovery-image.txt`. Argo CD manifest SHA-256 is checked by the
  runbook steps (`sha256sum -c`), not by code under the frozen paths.
- §4: all eight rows equal `trial.py` `EXPERIMENTS` (`trial.py:42-53`): timeouts 900/1800/600/5400/900/5400/9900/1800,
  targets 300/900/120, samples 20/20/20/5/1/5/5/0.
- §5: tenant parity (odd a, even b) matches `run_trial.sh:60` for every listed n; arm order odd-k baseline-first,
  even-k optimized-first (EXPERIMENT_PLAN §15.6) holds for pairs 1–8; reserve tenants match §15.6; reserve trigger and
  stop rule match §15.3; CLI forms `h2 <n> p<k>`, `baseline_manual <n> batch <sheet> p<k>`, `h5_pair <n> p<k>
  reserve` exist (`run_trial.sh:5-18,40-48`).
- §6: every row recomputed: 155+70 min = 3.8 h ≈ 1.9 USD; 293+70 = 6.1 h ≈ 3.3; 243+70 = 5.2 h ≈ 2.8; 300+85 =
  6.4 h ≈ 4.0 at 0.6 USD/h; 189+70 = 4.3 h ≈ 2.5; totals 21.5 h / 12.0 USD, 25.8 h / 14.5 USD; 78 − 2.8 ≈ 75;
  75 − 17 = 58. Cycle times match `P8-T4.2_PILOT_20261209.md` (H1 2.9, H2 12.1–12.5, H4 7.6–9.3, H6 17.3, suite
  11.6 + 5, `down.sh` 24.3).
- Addendum A1: `git diff --stat campaign-v1 campaign-v1.1 -- infra gitops/platform workloads experiments
  docs/experiments/EXPERIMENT_PLAN.md` = 7 files, 14+/7−, only RUN_ID guards, their messages, test cases and one test
  comment. `down.sh` blob at `campaign-v1.1` = `0f50330d54e3`. Regexes: `^P[4-9]-L3-`, `^P[6-9]-L3-`, `^P[89]-L3-`
  accept P9, refuse P10 (anchored single digit), P3, L2 and malformed dates. `gitops/` and `docs/runbooks/` unchanged
  between the tags.
- Addendum A4: per-service sums 19.02 and 21.19 and the column of changes 2.17 are exact; 100 − 2.39 − 21.19 = 76.42;
  76 − 17 = 59.
- Cost lines across files: 15.2–15.6, 13.2–14.6, 5.2–6.6 (= 3.0–4.4 + 2.17), 21.19, ~76 agree in
  `P8_L3_WINDOW_20261207.md`, `P8-T4.2_PILOT_BASELINE_20261209.md`, SPEC-P8 `:510-511` and addendum A4. Older
  estimates (4.9–6.3, 5.8–7.2, ~75 left) remain only where they are labelled as replaced by Bills.
- ADR-0010 and ADR-0011 are `ACCEPTED`.

## SPEC-P8 unticked boxes and what P8-T5 still needs

| Line | Box | State |
|---|---|---|
| `:267` | P8-T0 `export_metrics.sh includeIdle=true` | moved to the start of P9-1 (addendum A3); audit lists it as carried, not done |
| `:415` | Owner predicts RPO before the first run | skipped by the owner 07/12; moved to the teach-back |
| `:505` | Acceptance audit in `docs/evidence/p8/` | not written |
| `:512` | Independent review incl. freeze record | this report; tick only after the findings are answered |
| `:513` | Owner teach-back on §7 | pending (owner) |
| `:507` | Delayed inventory and billing; **ledger updated** | ticked, but ledger part not done (H2) |

## Could not verify

- Every owner quote and timestamp (freeze approval 15:15:38Z "Duyệt, push PR"; "Nới regex, tag mới"; "Sửa luôn";
  addendum approval relayed 04:47:34Z "Nhắn nó làm", given to a compound question; tag instructions). Only the
  repository text was read.
- Bills figures (19.02, 21.19, per service, net 0) and the 07/12 partial reading 11.25: owner screen readings.
- Raw outputs under `~/zdr-p8-raw/…` and untracked `experiments/runs/pilot-p8/` (PASS/CLEAN lines, `git_dirty=false` in
  the last pilot manifest, M1–M6 PASS, probe 7/7, inventories CLEAN at the cited times). By project rule they stay
  outside Git; the evidence files cite them by path and time only.
- Freeze record test counts at `f1b1f1f` itself: re-run at `campaign-v1.1` instead (same counts, table above); the
  runner, analysis and test files are identical between the two commits. `gitops/check.sh` was not re-run.
- That the annotated tags were created on the owner's instruction, and Linear state of DRF-101.
- EKS behaviour of the F1–F5 fixes (no AWS in this review).

## Inputs the acceptance audit should cite

1. Freeze: `docs/experiments/FREEZE_RECORD_campaign-v1.md` (tag `campaign-v1` → `648ce39`), addendum
   `FREEZE_RECORD_campaign-v1_ADDENDUM.md` (tag `campaign-v1.1` → `6956854`), plus the A5 this review asks for (H1, M1,
   M2, L1–L3).
2. Drift: `P8-T1_DRIFT_SPIKE_20261207.md`, `P8-T2_DRIFT_LAB_20261207.md`, ADR-0010 (M1 NOT_CORRECTED as the limit).
3. Recovery: `P8-T3_RECOVERY_20261207.md`, ADR-0011, runbook `P8_RDS_RECOVERY.md` executed by the owner 07/12.
4. P7 carry-over: `P8-T0_EKS_20261207.md` and the updated P7 audit (after M4).
5. Pilot and cycle times: `P8-T4.2_PILOT_20261209.md`, `P8-T4.2_PILOT_BASELINE_20261209.md`; harness fixes PR #139,
   runners PR #140, addendum PR #142.
6. Windows, teardown, delayed inventory, Bills: `P8_L3_WINDOW_20261207.md` (incident section, with the M3 wording),
   `P8-T4.2_PILOT_BASELINE_20261209.md` "Bills read 10/12", addendum A4, `COST_LEDGER.md` after H2.
7. Test results of this review (table above) and the offline test files: `infra/p8-window/tests/down_offline.sh`,
   `infra/p4-window/tests/cleanup_guard.sh`, `tests/experiments/run_trial_offline.sh`, `tests/experiments/*.py`,
   `tests/experiments/drift_scripts_offline.sh`.
8. Limits: D14 broad role; M1 not corrected (ownership); the pilot gaps of M5 with the owner's acceptance; the
   incident as a separate line outside the P8 cap; the teach-back result from demonstration only.

## Response (implementing session, 10/12)

The report above is copied unchanged from the reviewer's note. Claude, the implementing session, checked H1, H2, M1
and M3 against the code before fixing. The owner approved A5–A6 at 2026-12-10T05:42:34Z; the review box in SPEC-P8 P8-T5 is closed.

| Finding | Answer | Where |
|---|---|---|
| H1 | Gate read widened to `infra gitops workloads experiments tests` and the baseline runbooks, excluding `gitops/requests` and `experiments/runs`; empty at 10/12. `git_dirty` gap recorded as a stated limit, plus a `git status` check at the gate | addendum A5 |
| H2 | December readings and window rows appended; the 29/11 row marked as not having taken place | `docs/finops/COST_LEDGER.md` §5; SPEC-P8 P8-T5 box note |
| M1 | Reserve arms renumbered n=96, 97, 98 (same tenants) | addendum A5 |
| M2 | Blobs of the three baseline runbooks recorded; runbooks added to the gate read | addendum A5 |
| M3 | Called a remainder estimate, not a bound: window 05/12 about 15–16 USD, overrun about 13–15; 07/12 counted 1.4–2.4; P8 total about 4.6–6.6 | `P8_L3_WINDOW_20261207.md`, `P8-T4.2_PILOT_BASELINE_20261209.md`, SPEC-P8, ledger |
| M4 | P7 audit §7, §1, §3 and conclusion updated: delayed inventory CLEAN 03/12; Bills cannot split P7, `billed_*` unchanged | `P7_ACCEPTANCE_AUDIT_20261202.md` |
| M5 | The three gaps and their mitigations listed; owner accepted them as a recorded deviation, 05:42:34Z | addendum A6 |
| L1 | Run id form stated; warm-ups numbered 901–905 | addendum A5 |
| L2 | Replacement numbers keep the slot's parity | addendum A5 |
| L3 | P9-R gets its batch warm-up; P9-R about 4.5 h, 2.6 USD | addendum A5 |
| L4 | Left as is (comment change would alter a frozen blob); recorded | addendum A5 |
| L5 | Dated update line | `P8-T0_EKS_20261207.md` |
| L6 | 07:54:37Z, from `inventory_done` in the raw output | `P8_L3_WINDOW_20261207.md` |
| L7 | "private RFC 1918 range not used by the VPC" | `P8-T1_DRIFT_SPIKE_20261207.md` |
| L8 | Status line and "Actual" notes under D17, §11 and A16 | SPEC-P8 |

Changes are documents only. `git diff --stat campaign-v1.1 HEAD` over the widened gate paths stays empty.
