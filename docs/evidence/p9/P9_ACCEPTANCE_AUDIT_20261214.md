# DRF-110 (P9-T6): P9 acceptance audit (14/12/2026)

> **TL;DR**
> - **Campaign:** `campaign-v1` ran in six AWS windows, 10–13/12, with 93 attempted trials (92 bundles with a manifest,
>   plus H4 2 without one). Every registered sample is complete. Every window ended `RESULT: CLEAN`.
> - **Hypotheses** (read from `hypothesis_decisions.json`, tag `dataset-v1`): H1, H2, H3 (RAG and batch), H4, H5 and H6
>   all **PASS**. The figures are in §3.
> - **Reproduced 14/12:** the coded and manifest-only outputs are byte-identical to `dataset-v1`, except the two files
>   that record the commit and time (§4).
> - **Cost:** P9 used 12.98 of its 17 USD cap by Bills. The project has used 36.56 of 100 USD.
> - **Limits:** batch ran on CPU, not GPU; n is small; one operator; H4 has a 5 s floor and a 60 s period; Spot billing
>   is unexplained; "0 manual interactions" holds only because the runner made the commit (§6).
> - **Independent review:** done 14/12 by OpenAI Codex (GPT-6.3-astra), an owner-approved deviation (§7). 3 findings,
>   all confirmed, all wording in this audit, all fixed; re-review APPROVE. No number or decision changed.
> - **Open:** the owner teach-back P7–P9 (§8).

- **SPEC:** `.agent/specs/SPEC-P9_OFFICIAL_CAMPAIGN.md` §1, §4, §5 P9-T6, §7, §8. Linear DRF-110.
- **Written by:** Claude (Opus 5.5), the session implementing P9-T6. This file is **not** the independent review; §7
  holds that review once it has happened.
- **Dataset:** tag `dataset-v1` → `a30d7ad`; analysis outputs `experiments/analysis/campaign-v1/` (`coded/` main,
  `manifest-only/` appendix). Results are called results only from these files (SPEC-P9 negative boundary 9).
- **Redaction:** no account ID, ARN, IP, endpoint, node name, queue URL or resource ID. Raw files stay under
  `~/zdr-p8-raw/` outside Git.

## 1. P9 completion rule (SPEC-P9 §8)

| Condition | Status | Evidence |
|---|---|---|
| Each experiment has its registered number of included official runs | **met** | §2 table; `coded/summary_by_experiment.csv` |
| Every attempted run in the ledger with its bundle and hashes | **met, one recorded exception** | 92 rows in `coded/trial_ledger.csv`; H4 2 has no manifest and no `hashes.sha256`, and its row is in `coded/no_manifest_trials.csv` with the sha256 of its five files (A10, P9-T5 decision 2). Claude checked all 92 `hashes.sha256` on 14/12: 673 files, 0 mismatches |
| Every exclusion has a registered code and a prior owner decision | **met** | §2.2; addenda A7, A9 and A10, approved before the primary analysis of 14/12 |
| All ten manual baseline sheets exist | **met** | 5 RAG and 7 batch (6 included, baseline 4 excluded) in the ledger; sheets are in the bundles |
| Every window has a CLEAN immediate and later inventory | **met** | §5 |
| Analysis reproduced from raw files with a decision for each hypothesis | **met** | §3, §4 |
| Bills appended, reconciled or `PENDING` | **met** (Spot days unexplained, §6 item 5) | `P9-T5_BILLS_20261214.md` |
| Dataset frozen and tagged | **met** | `coded/dataset_freeze.json`; tag `dataset-v1` → `a30d7ad` |
| Independent review recorded findings and limits | **met** | §7: OpenAI Codex (GPT-6.3-astra), owner-approved deviation; 3 findings, 3 confirmed and fixed; round 2 APPROVE |
| Owner `PRACTICED` + `EXPLAINED` for trial accounting and the statistics | **`PRACTICED` only** | §8 |

## 2. Acceptance scenarios (SPEC-P9 §4)

### 2.1 Scenario → evidence

| # | Scenario | Status | Evidence | Deviations and limits |
|---|---|---|---|---|
| 1 | A window starts only from the freeze | **met with deviations** | "Gate" table of each window file: A5 diff empty against the tag in force, `gitops/check.sh` PASS, IP checked (not printed), `inventory.sh` CLEAN, plan count and `plan_assert.sh` PASS | P9-2 changed from `campaign-v1.2` to `campaign-v1.3` mid-window, before any batch trial (A8). `terraform apply` started 20 s before the approved start in P9-R and in the second P9-4 window (their deviations 3 and 8). P9-3 and P9-R used other run ids than `P9_WINDOW.md` §5 proposed |
| 2 | Each blueprint is warmed before it is counted | **met** | Warm-ups 901, 902 (×2), 903, 904, 905 and 906 are all `WARMUP_NOT_OFFICIAL` in the ledger and in no official figure | 906 is an extra warm-up for the second P9-4 window (A10). The first 902 stopped at preflight (A8) |
| 3 | Every run is a complete, immutable bundle | **met with one exception** | Quarantined bundles: 0 in every window file. Hash checks in the window files (175 + 117 + 83 + 56 + 53 + 189 = 673 files), repeated by Claude 14/12 | H4 2 has events, the drift files and the before inventory, but no `facts.json`, so no manifest (P9-T4 `…20261213.md` deviation 4; A10) |
| 4 | Samples are complete | **met** | §2.2 | — |
| 5 | Failures and exclusions are honest | **met** | 13 excluded rows plus H4 2, each with a §11.2 code (§2.2). No included trial failed. Make-ups: H2 21 (for 13), H4 21 and 22 (for 13 and 2), H6 6 (for 3) | H6 6 should have been H6 7 under A5 L2; this is a numbering deviation only (A10). The A7 and A9 codes are applied by the classification file, not by editing manifests (P9-T5 decision 1) |
| 6 | Cost pairs are pre-matched | **met with deviations** | `coded/pairs.csv`: p1, p2, p3, p6, p7 `SPOT` and counted; p4 not counted (baseline excluded); p5 `INCOMPLETE` (baseline cost null). Reserve pairs 6 and 7 triggered by p4 and p5; pair 8 not run. Every arm records capacity type; 0 On-Demand fallback | Batch baselines ran in their pair's tenant, not always `tenant-a` (A9). Reserve pair 6 moved to P9-3 and back (A9) |
| 7 | Manual baselines are the owner's | **met** | RAG baseline n=1–5: 11 interactions each. Batch baseline n=1–7: 22–28 interactions (ledger `manual_interactions`). The owner typed every one in their own terminal | Baseline 4 excluded: Claude cued the owner before the runner was ready (A9) |
| 8 | Trials fit the MFA session | **met with deviations** | The queue checked session time before each trial (window files) | H2 13: an MFA refresh during the trial stalled the collector (excluded, A9). Baseline 5: cost null after a refresh was skipped (A9). P9-4: about 3 h idle while the owner slept at an MFA cue (deviation 5 there) |
| 9 | Every window ends clean | **met** | §5 | — |
| 10 | The analysis is reproducible | **met with a deviation** | Two coded and two manifest-only runs on 14/12 gave the same hashes (`P9-T5_ANALYSIS_20261213.md` §3.1). Repeated by Claude 14/12 (§4) | The analysis runs through `experiments/analysis/classify_analyze.py`, which imports the frozen `trial.py` unchanged and applies the classification file (P9-T5 decision 1 "A+"). The scenario names `trial.py analyze` alone |
| 11 | Billing is appended, not rewritten | **met** | Readings 12/12 (`P9-T3_WINDOW_20261210.md`), 13/12 (`P9-T4_WINDOW_20261213-02.md`) and 14/12 (`P9-T5_BILLS_20261214.md`), each a new section or file | Reconciliation by UTC day through the Cost Explorer console, not per window (P9-T5 decision 3) |
| 12 | The dataset is frozen | **met** | `coded/dataset_freeze.json` lists every input and output with its hash; secret scan 0 hits (P9-T5 §3.1); tag `dataset-v1` | — |

### 2.2 Counts per experiment

From `coded/summary_by_experiment.csv` (dataset-v1), with H4 2 added from `coded/no_manifest_trials.csv`.

| Experiment | Attempted | Included | Excluded (code) | Success | Registered |
|---|---:|---:|---|---|---:|
| `H1_RAG_PROVISIONING` | 21 | 20 | 1: 901 `WARMUP_NOT_OFFICIAL` | 20/20 | 20 |
| `ISOLATION_SUITE` | 3 | 1 | 2: suite 1 `OPERATOR_PROTOCOL_VIOLATION`, suite 2 `EVIDENCE_PIPELINE_FAILURE` (A7) | 1/1 | 1 |
| `BASELINE_RAG_MANUAL` | 5 | 5 | 0 | 5/5 | 5 |
| `H2_BATCH_READINESS` | 25 | 20 | 5: 902 ×2, 903, 905 `WARMUP_NOT_OFFICIAL`; H2 13 `EVIDENCE_PIPELINE_FAILURE` (A9) | 20/20 | 20 |
| `BASELINE_BATCH_MANUAL` | 7 | 6 | 1: baseline 4 `OPERATOR_PROTOCOL_VIOLATION` (A9) | 6/6 | 5 + reserve |
| `H5_RESERVE_OPTIMIZED` | 2 | 2 | 0 | 2/2 | reserve only |
| `H4_DRIFT_REMEDIATION` | 24 (23 + H4 2) | 20 | 4: 904, 906 `WARMUP_NOT_OFFICIAL`; H4 2, H4 13 `EVIDENCE_PIPELINE_FAILURE` (A10) | 20/20 | 20 |
| `H6_RECOVERY` | 6 | 5 | 1: H6 3 `SAFETY_ABORT_BEFORE_T0` | 5/5 | 5 |
| **Total** | **93** | **79** | **14** | | **76** + reserve |

The campaign used four of the eight exclusion codes registered in EXPERIMENT_PLAN §11.2 (review finding 1). The tool's own `summary_by_experiment.csv` shows H4 attempted
23 because H4 2 has no manifest; 24 is the real count (P9-T5 §3.1).

## 3. Hypothesis decisions

Read from `experiments/analysis/campaign-v1/coded/hypothesis_decisions.json` at `dataset-v1`. Durations in seconds,
nearest-rank p95 over the successful included trials; values rounded to 0.1 here, the JSON holds the full value.

| Hypothesis | Measure | Value | Target | Decision |
|---|---|---|---|---|
| H1 | RAG provisioning p95 (p50; min–max) | 66.2 (60.0; 58.8–67.6) | ≤ 300 | **PASS** |
| H2 | Batch readiness p95 (p50; min–max), CPU | 82.2 (60.4; 45.8–84.5) | ≤ 900 | **PASS** |
| H3 RAG | Success rate | 20/20 | as registered | **PASS** |
| H3 batch | Success rate | 20/20 | as registered | **PASS** |
| H4 | Drift remediation p95 (p50; min–max), M3, poll 60 s | 60.6 (8.0; 5.3–60.6) | ≤ 120 | **PASS** |
| H5 | Pooled saving ratio over 5 `SPOT` pairs (7 pairs attempted, 6 official, 1 `INCOMPLETE`, 0 fallback; the JSON field `pairs_run` = 6 counts official pairs only) | 0.916 | ≥ 0.40 | **PASS** |
| H6 | Recovery success; RTO 338.4–787.4, RPO 204.7–417.0 | 5/5 | ≥ 4/5 | **PASS** |

Secondary, exploratory figures (not decisions) are in `campaign-v1/secondary_exploratory.json` and P9-T5 §3.1.

## 4. Reproduction check by Claude (14/12, before the review)

Run from this branch at `c569d43`, outputs in a scratch folder outside the repository:

```bash
python -I experiments/analysis/classify_analyze.py experiments/runs/campaign-v1 \
  experiments/analysis/classification_campaign-v1_20261214.json "$S/coded"                 # rc 0, all PASS
python -I experiments/analysis/classify_analyze.py experiments/runs/campaign-v1 \
  experiments/analysis/classification_campaign-v1_20261214.json "$S/mo" --manifest-only   # rc 0
bash experiments/analysis/tests/classify_analyze_offline.sh                                # 19 PASS, rc 0
```

| Check | Result |
|---|---|
| `cmp` of every file in `coded/` and `manifest-only/` against the run | 8 of 10 identical in each; `classification_applied.json` differs only in `commit`; `dataset_freeze.json` differs only in `created_utc` and that file's hash in `outputs` |
| `inputs` of `dataset_freeze.json` | identical (the 92 bundle hashes) |
| All 92 `hashes.sha256` (`sha256sum -c`) | 673 files, 0 mismatches |
| Redaction scan of tracked files (12-digit numbers in ARNs, resource-ID shapes, public IPv4, EKS, RDS and SQS hosts) | only placeholders (`000000000000`, `123456789012`, made-up IDs in tests and mocks) and number strings in SVG path data |

This is Claude's own check. The independent review (§7) repeats it.

## 5. Windows, teardown and cost

| Window | Plan label | Content | Cap (USD) | Teardown | Later inventory |
|---|---|---|---:|---|---|
| `P9-L3-20261210-01` | P9-1 | includeIdle export, 901, suites 1–2, H1 1–20, RAG baseline 1–5 | 2.5 | CLEAN 10/12 10:45:12Z | CLEAN 11/12 09:58:08Z |
| `P9-L3-20261210-02` | P9-2 | suite 3, 902 ×2, pairs 1–3, H2 1–10 | 4.3 | CLEAN 10/12 18:45:07Z | CLEAN 11/12 09:59:59Z |
| `P9-L3-20261212-01` | P9-3 | 903, pairs 4–5, H2 11–19 | 3.6 | CLEAN 12/12 13:03:16Z | CLEAN 12/12 13:41:52Z (P9-R gate) and 14/12 |
| `P9-L3-20261212-02` | P9-R | 905, reserve pairs 6–7, H2 20–21 | 3.4 | CLEAN 12/12 17:38:21Z | CLEAN 14/12 |
| `P9-L3-20261213-01` | P9-4 (first part) | both labs, 904, H4 1–2, H6 1–6 | 5.2 | CLEAN 13/12 01:15:12Z | CLEAN 14/12 |
| `P9-L3-20261213-02` | P9-4 (rest of H4) | both labs, 906, H4 3–22 | 3.1 | CLEAN 13/12 07:51:20Z | CLEAN 14/12 04:51:57Z (account-wide) |

- `inventory.sh` reads the whole account, so the 14/12 read covers the last four windows; the gate inventory of
  each later window was also CLEAN.
- Bills: P9 used **12.98 USD** of the 17 USD cap (3.94 for P9-1 and P9-2, plus 9.04 for the other four windows). The
  project has used **36.56 of 100 USD** (`P9-T5_BILLS_20261214.md` §3).
- `export_metrics.sh includeIdle=true` ran in P9-1 (`P9-T2_WINDOW_20261210.md` timeline, A3).
- No Cost Explorer API call was made; the owner read the console.

**Deviations from the SPEC-P9 plan, in short.** The plan had four windows plus P9-R over 10–12/12; the campaign used
six windows over 10–13/12. A7 and A8 are the two harness fixes (`campaign-v1.2`, `campaign-v1.3`); A9 and A10 are
classifications and plan changes. The per-window deviations are listed in each window file's "Deviations" section.

## 6. Limits (go to the report)

1. **CPU instead of GPU.** Every batch trial (H2, H3 batch, H5) ran on CPU instances: `m5.large` and `c6i.large` were observed in the ledger
   (`m6i.large` is allowed by the batch NodePools, freeze record §2 row 3, but appears in the ledger only
   for the RAG trials; review finding 2), label
   `CPU_SUBSTITUTE_FOR_GPU` (ADR-0009, EXPERIMENT_PLAN line 34). Nothing is extrapolated to GPU.
2. **Small n.** 20 trials for H1, H2 and H4; 5 for H6; 5 counted pairs for H5. A 20/20 success rate has a
   Clopper–Pearson 95 % interval of [0.832; 1], and 5/5 one of [0.478; 1]. There is a 64 % chance that 20 trials
   contain a value above the true p95; about 59 trials are needed for 95 % (`secondary_exploratory.json`). For H6, the
   p95 is the maximum and only descriptive.
3. **A single operator.** The person who designed the platform also ran every manual baseline, so practice and
   intent can shape the baseline times (SPEC-P9 risk 10). The manual figures are a descriptive comparison (P9-T5
   decision 6).
4. **H4 measurement.**
   - The observer polls every 5 s, so durations come in steps of about 5 s: 10 of 20 read 5.3–5.7 s, which means "at
     most about 5.5 s".
   - The provider reconciles every 57–63 s (`--poll` 60 s). The p95 and the maximum (about one period) are the claim;
     the median comes from the trial cadence, not the platform (P9-T5 §5).
   - H4 measures M3 only. M1 (a rule added outside Git) is not corrected (ADR-0010).
   - H4 2 and H4 13 were fixed within about 1 s, before the first poll, and are excluded. Dropping them biases the times
     upward (conservative); with them, p95 stays 60.6 s.
5. **Spot billing unexplained.** On both batch days, the Spot difference between Bills and the computed cost is
   `NEEDS_REGISTERED_CAUSE` with no C1–C8 cause, so it is reported as unexplained (COST_MEASUREMENT §5). The observed
   reason is that only the cost-pair arms collected a cost. On-Demand is `WITHIN_TOLERANCE` on 10/12, and on 12/12 with the baseline 5 re-collection (`P9-T5_BILLS_20261214.md` §4).
6. **"0 manual interactions" for H1 and H2.** The ledger shows 0 because the runner wrote, committed and pushed the
   request itself (`experiments/run_trial.sh` `push_request`, lines 197–215). A real user must make that commit or
   PR, so the honest figure is **about 1–2 interactions** against 11 (RAG) and 22–28 (batch) for the manual path.
7. **H6 includes a human.** Two typed approvals per trial. RTO includes the approval wait (10.9–449.6 s), and RPO is
   set by when the snapshot was taken.
8. **H5 is a ratio of computed costs.** The two arms run different workloads by design. Bills reconcile per day only.
9. **Broad Terraform role** (SPEC-P8 D14 deferral), as in P8.
10. **Clusters differ by window.** H2 ran in three clusters and H4 in two; the window of each run is in its manifest.

## 7. Independent review

### 7.1 Deviation from SPEC-P9 P9-T6 (owner-approved)

SPEC-P9 §5 P9-T6 says "Independent review by a separate Claude session (same model family, stated as such)". The
review is done instead by an **OpenAI model through Codex**, on the owner's ChatGPT Plus account, in a tight scope.

- Owner's words to the coordinator session, 14/12, verbatim: "có nhưng mà nhớ openai gpt nó hay bị over engineering
  nên để nó review trong phạm vi thôi tránh mở rộng rồi bắt bẻ quá kỹ không cần thiết".
- Approval in this session: question "Lệch SPEC-P9 P9-T6: review độc lập do mô hình OpenAI (Codex, ChatGPT Plus của
  bạn) làm, trong phạm vi hẹp, thay vì một session Claude riêng. Bạn ok ghi lệch này vào audit không?"; answer,
  verbatim: "ok"; recorded at 2026-12-14T08:31:41Z (UTC time Claude recorded the answer).
- Effect: the reviewer is from a different model family than the implementer. The scope is fixed by the brief
  `P9-T6_REVIEW_BRIEF_20261214.md` (six checks, at most 10 findings).

### 7.2 Review record

Filled only after the review has happened. Empty fields mean it has not happened.

| Field | Value |
|---|---|
| Reviewer (tool, account) | OpenAI Codex, run by the owner on their ChatGPT Plus account, in this worktree folder |
| Model and version, as the owner read it in the UI | GPT-6.3-astra (the report's own line "OpenAI Codex — GPT-6.3-astra"; the owner confirmed the UI shows the same, answer "Đúng như vậy") |
| Date and time (UTC) | 14/12; the reviewer gave no time. The owner pasted the report into this session; Claude recorded 2026-12-14T09:07:04Z |
| Repository revision reviewed | `e39405d` (this branch, clean working tree) |
| Brief | `docs/evidence/p9/P9-T6_REVIEW_BRIEF_20261214.md`, sha256 `589cc19a4dcc6ffd2430bbe528eea58534737b0e3fcdc7670bb7c7c143cfa5ca` |
| Checks run | a, b, c, d, e, f (all six) |
| Overall verdict (reviewer's line) | "REQUEST CHANGES — audit corrections only." (full line in the raw report) |

**Raw report** (verbatim, as pasted by the owner; nothing redacted, it holds no identifier):

```text
REVIEWER: OpenAI Codex — GPT-6.3-astra
CHECKS RUN: a ran, b ran, c ran, d ran, e ran, f ran
FINDINGS

1. [BLOCKER] docs/evidence/p9/P9_ACCEPTANCE_AUDIT_20261214.md:74
Evidence: `sed -n '395,402p' docs/experiments/EXPERIMENT_PLAN.md | wc -l` → 8 registered exclusion codes. The campaign used four distinct codes. All 14 exclusions are allowed and recorded.
Fix: Replace the sentence with “The campaign used four of the eight exclusion codes registered in EXPERIMENT_PLAN §11.2.”
2. [BLOCKER] docs/evidence/p9/P9_ACCEPTANCE_AUDIT_20261214.md:139
Evidence: `awk -F, '$5~/BATCH|H5/ && $10=="INCLUDED"{print $18}' experiments/analysis/campaign-v1/coded/trial_ledger.csv | sort | uniq -c` → 14 `c6i.large`, 14 `m5.large`, zero `m6i.large`. The latter appears only in RAG trials.
Fix: List `m5.large` and `c6i.large` as observed batch instance types. Retain the CPU substitution limitation.
3. [MINOR] docs/evidence/p9/P9_ACCEPTANCE_AUDIT_20261214.md:89
Evidence: `awk -F, 'NR>1 {print $1,$2,$3}' experiments/analysis/campaign-v1/coded/pairs.csv` → seven executed pairs, six official pairs, five counted Spot pairs. The reported ratio and decision are correct.
Fix: Replace “6 pairs run” with “7 pairs attempted, 6 official, 1 INCOMPLETE, 0 fallback”.

NOT IN SCOPE, FOR LATER

* `docs/experiments/FREEZE_RECORD_campaign-v1_ADDENDUM.md:276` records the first 902 warm-up as `SAFETY_ABORT_BEFORE_T0`. Its manifest and window evidence correctly distinguish `result_status=SAFETY_ABORT` from `exclusion_reason_code=WARMUP_NOT_OFFICIAL`.

VERDICT: REQUEST CHANGES — audit corrections only. Both analyses reproduce with all hypotheses PASS, 19/19 offline tests pass, all five sampled bundles match their ledger, all exclusions are valid, and no real identifier or secret was detected by the requested scans. No dataset changes or experiment reruns are needed.
```

**Verdict per finding** (Claude checked each one against the files, 14/12):

| Id | Severity (reviewer) | Claim | Claude's check | Verdict | Action |
|---|---|---|---|---|---|
| 1 | BLOCKER | §11.2 registers 8 codes, not 4 | `sed -n 389,403p docs/experiments/EXPERIMENT_PLAN.md`: the table lists 8 codes (`SYNTHETIC_NOT_OFFICIAL`, `WARMUP_NOT_OFFICIAL`, `DUPLICATE_RUN_ID`, `WRONG_ARTIFACT_VERSION`, `CLOCK_SKEW_OUT_OF_BOUND`, `EVIDENCE_PIPELINE_FAILURE`, `OPERATOR_PROTOCOL_VIOLATION`, `SAFETY_ABORT_BEFORE_T0`); the ledger uses 4 of them | **CONFIRMED** | §2.2 sentence fixed as proposed. The brief carries the same wording ("four codes", lines 25 and 86); it stays unchanged because it is the reviewed file with the hash above. No count or decision changes |
| 2 | BLOCKER | No batch trial ran on `m6i.large` | `awk -F, 'NR>1{print $5,$18,$19}' coded/trial_ledger.csv \| sort \| uniq -c`: H2 15 `c6i.large` + 9 `m5.large` Spot (1 empty: the preflight-aborted 902), H5 reserve 2 `c6i.large`, batch baselines 7 `m5.large`; `m6i.large` only in H1 (21) and the RAG baseline (5). Included batch rows: 14 `c6i.large`, 14 `m5.large`, as the reviewer says | **CONFIRMED** | §6 item 1 now lists the observed types; the CPU limit stays |
| 3 | MINOR | "6 pairs run" understates the pairs | `coded/pairs.csv`: 7 rows (p1–p7), p4 `official=False`; `experiments/lib/trial.py` lines 446–448 set `pairs_run` to the number of official pairs (6) | **CONFIRMED** | §3 H5 row now says 7 attempted, 6 official, and what the JSON field counts. Ratio 0.916 and PASS unchanged |

**Not in scope, for later** (reviewer's list, recorded without action):

- Addendum A8 (`FREEZE_RECORD_campaign-v1_ADDENDUM.md` line 276) says the first 902 warm-up "keeps its code
  `SAFETY_ABORT_BEFORE_T0`"; the ledger gives it `result_status` `SAFETY_ABORT` and exclusion code
  `WARMUP_NOT_OFFICIAL`. Claude checked: the ledger row agrees with the reviewer. The addendum is an approved record and
  is not edited here; a correction note, if the owner wants one, goes in a later addendum.

**Outcome of round 1.** 3 findings, 3 confirmed, all wording in this audit; no number, decision, bundle or analysis
output changes. The reviewer reproduced both analyses, the offline test (19/19), five sampled bundles and the
exclusions, and its scans found no real identifier or secret. Fixes in `9c78be9`.

### 7.3 Round 2: re-review of the fixes

The owner asked for a re-review of the fixes ("để nó re review phần sửa hồi nãy"). Same reviewer and model (the
report's own line; the owner did not report a different UI name). Revision `9c78be9`, clean working tree. Report
pasted into this session; Claude recorded 2026-12-14T09:11:09Z.

**Prompt** (verbatim, as given to the owner in chat):

```text
Re-review, P9-T6 (round 2). You are the same read-only reviewer as in round 1. The repository is the current folder.

RULES (unchanged from round 1)
- Read-only: no edits, no git add/commit/push/branch/tag/stash. Write only to a temp folder outside the repo if needed.
- No AWS, no network, no installs. Never open ~/zdr-p8-raw/ or *.tfvars. Never print an account ID, ARN, IP, endpoint
  or resource ID; write <redacted> with file and line.
- Use bash from the repository root.

SCOPE: ONLY the fixes for your round-1 findings. Nothing else.
Commit under review: 9c78be9 (round 1 reviewed e39405d).

1. Show the change:
   git log --oneline -1 9c78be9
   git diff e39405d 9c78be9 -- docs/evidence/p9/P9_ACCEPTANCE_AUDIT_20261214.md

2. For each round-1 finding, decide RESOLVED or NOT RESOLVED, checking the new text against the files:
   F1 (exclusion codes): audit §2.2 sentence vs docs/experiments/EXPERIMENT_PLAN.md §11.2 and the ledger codes.
   F2 (batch instance types): audit §6 item 1 vs
       awk -F, 'NR>1{print $5,$18,$19}' experiments/analysis/campaign-v1/coded/trial_ledger.csv | sort | uniq -c
       and docs/experiments/FREEZE_RECORD_campaign-v1.md §2 row 3.
   F3 (H5 pairs): audit §3 H5 row vs experiments/analysis/campaign-v1/coded/pairs.csv,
       coded/hypothesis_decisions.json and experiments/lib/trial.py lines 446-448.

3. Check the new review record in audit §7.2:
   - the "Raw report" block equals your round-1 report;
   - each claim in the "Claude's check" column is true (run the command it names).

OUT OF SCOPE: everything not changed by 9c78be9; style; wording you merely prefer; method, thresholds, statistics;
best-practice suggestions. A NEW finding is allowed only if the fix itself introduced a wrong number, a wrong claim
or a leak. At most 3 new findings.

REPORT (reply with exactly this):
REVIEWER: <tool and model name as shown to you>
F1: RESOLVED | NOT RESOLVED — <one line with evidence>
F2: RESOLVED | NOT RESOLVED — <one line with evidence>
F3: RESOLVED | NOT RESOLVED — <one line with evidence>
§7.2 RECORD: OK | NOT OK — <one line>
NEW FINDINGS (at most 3, or "none"):
<id>. [BLOCKER|MAJOR|MINOR] <file>:<line> — Evidence: <command -> output> — Fix: <one line>
VERDICT: <one line>
```

**Raw report** (verbatim, as pasted by the owner; trailing spaces dropped):

```text
REVIEWER: OpenAI Codex — GPT-6.3-astra
F1: RESOLVED — Audit line 75 correctly states that four of eight registered exclusion codes were used.
F2: RESOLVED — Audit lines 140–143 match the ledger and freeze record. Included batch trials used 14 `c6i.large` and 14 `m5.large`.
F3: RESOLVED — Audit line 90 matches all three sources. Seven attempted pairs, six official, five SPOT, one incomplete, zero fallback. Ratio 0.916424, PASS.
§7.2 RECORD: OK — Round-1 report content preserved, with Markdown whitespace and bullet formatting differences only. All three Claude checks independently confirmed.
NEW FINDINGS (at most 3, or "none"):
none
VERDICT: APPROVE — All three findings resolved at `9c78be9`. No new findings.
```

**Claude's check of round 2.** The lines the reviewer cites at `9c78be9` hold the fixed text: line 75 (§2.2
sentence), line 90 (H5 row), lines 140–143 (§6 item 1). The "whitespace and bullet formatting" difference is between
the reviewer's own output and the text the owner pasted; §7.2 keeps the pasted text. **Verdict: CONFIRMED.**

**Review outcome.** Two rounds. Round 1: 3 findings, all confirmed and fixed. Round 2: all 3 resolved, no new finding,
reviewer verdict APPROVE.

## 8. Learning and teach-back (SPEC-P9 §3, §7)

- **Practiced by the owner:** approved every window and cap; typed all 12 manual baselines and every H6 approval; did
  every MFA refresh; decided every exclusion (A7, A9, A10) and the seven P9-T5 questions; read Bills.
- **Teach-back held 14/12** (13:10–15:45Z), P9, P8 and P7 questions, with context and hints at the owner's request.
  Verbatim answers, results and the proposed learning status: `P9-T6_TEACHBACK_P7-P9_20261214.md`. Three areas were
  short on the first pass (the statistics used, snapshot restore, the baseline method); a six-question recheck
  without hints the same day passed 6/6 (record §6). Proposed: `PRACTICED` + `EXPLAINED` for every area, owner to
  confirm.

| # | Question (SPEC-P9 §7) |
|---|---|
| 0 | RPO prediction (skipped in P8): a snapshot finishes at 10:00:00, the incident hits at 10:05:30. What RPO do you expect, and what sets it? |
| 1 | Batch trial 14 timed out waiting for capacity. Is it in the denominator of H3? In the p95 of H2? Why? |
| 2 | Compute nearest-rank p95 for 18 successful durations. Which value is it? |
| 3 | A run lost its end event because the collector crashed. What happens to it, and to the sample size? |
| 4 | Two of the five pairs ran their optimized arm on On-Demand. What can be claimed about H5, and what triggers pair 6? |
| 5 | Why can you not add five more RAG trials after seeing that the p95 is just above the target? |
| 6 | Bills for 11/12 are not visible on 12/12. What is in the dataset until they are? |
| 7 | H4 passed with a 60-second poll interval. State it in one sentence a reviewer could not call misleading. |
| 8 | Which results did not meet their target, and what do they still show? |

The P8 teach-back questions (SPEC-P8 §7) were deferred into this session (`P8_ACCEPTANCE_AUDIT_20261210.md` §8).
Learning status: `PRACTICED` for trial accounting and the statistics used; `EXPLAINED` only from the owner's own
answers. Claude does not fill it in.

## 9. Remaining

| Item | Who | Blocks |
|---|---|---|
| D5: second copy of the raw folders `~/zdr-p8-raw/P9-L3-*` (each window file lists it as the owner's step; no record of it in Git) | owner | the evidence-loss risk (SPEC-P9 risk 8) |
| PR for the teach-back record (audit PR #161 merged 14/12); owner confirms the learning status | owner approves | P9 "complete" (SPEC-P9 §8) |

## 10. Runbook (repeat the checks in §4)

```bash
S=$(mktemp -d)                                    # outside the repo
python -I experiments/analysis/classify_analyze.py experiments/runs/campaign-v1 \
  experiments/analysis/classification_campaign-v1_20261214.json "$S/coded"
python -I experiments/analysis/classify_analyze.py experiments/runs/campaign-v1 \
  experiments/analysis/classification_campaign-v1_20261214.json "$S/mo" --manifest-only
for f in experiments/analysis/campaign-v1/coded/*; do cmp -s "$f" "$S/coded/$(basename "$f")" || echo "DIFF $f"; done
# verify: only classification_applied.json and dataset_freeze.json print DIFF (same for manifest-only vs $S/mo)
(cd experiments/runs/campaign-v1 && for d in */; do [ -f "$d/hashes.sha256" ] && (cd "$d" && sha256sum -c --quiet hashes.sha256); done)
# verify: prints nothing (H4 2 has no hashes.sha256, by A10)
bash experiments/analysis/tests/classify_analyze_offline.sh       # 19 PASS, rc 0
# undo: rm -rf "$S"   (nothing in the repository changes)
```
