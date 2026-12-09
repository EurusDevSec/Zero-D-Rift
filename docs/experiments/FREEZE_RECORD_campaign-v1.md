# Campaign freeze record `campaign-v1` (EXPERIMENT_PLAN §2, §12.2; SPEC-P8 P8-T4.3)

> Status: **APPROVED by the owner 2026-12-09 about 15:15Z** (§8). The campaign is frozen at the commit that holds
> this file; the annotated tag `campaign-v1` (D15) is created on that merge commit only on the owner's instruction.
> After the first official trial, a material change makes a new campaign version (§12.2); it never edits this file.

## 1. Contract and code

| Item | Frozen value |
|---|---|
| Contract | `docs/experiments/EXPERIMENT_PLAN.md` **0.3.0**, last changed `c5ebd53` (07/12, approval of items (a)–(b)); unchanged since |
| Base code | `main` at `f1b1f1f` (PR #140: runners `h5_pair`, `baseline_manual`, charts); the tagged commit is the merge of the PR that adds this file (documents only) |
| Runner | `experiments/run_trial.sh` blob `da4993621016` |
| Analysis | `experiments/lib/trial.py` blob `098276fff331` (bundle, analyze, synth) |
| Cost | `experiments/lib/cost_calc.py` blob `982a2d85ff48`; `experiments/lib/collect_timeline.sh` blob `2a55d41b2a1f` |
| Teardown | `infra/p8-window/down.sh` blob `c0322b892872` |
| Batch profile | `experiments/profiles/batch-cpu-small-v1.json` blob `70cf630cca30`, `LOCKED_20261128` |
| Tests at the base | pytest 134 passed; `run_trial_offline.sh` 40/40; drift offline PASS; `gitops/check.sh` PASS |

`run_trial.sh` writes `commit_sha` and `git_dirty` (any tracked change under `infra`, `gitops`, `workloads`,
`experiments`) into every manifest. The in-repo Argo CD apps follow `main`, so the freeze is enforced at each P9 gate
by a read: `git diff campaign-v1 HEAD -- infra gitops/platform workloads experiments/lib experiments/run_trial.sh
experiments/profiles docs/experiments/EXPERIMENT_PLAN.md` must be empty. Only `gitops/requests` (written by the
runner) and evidence documents may change during the campaign.

## 2. Preconditions (EXPERIMENT_PLAN §2)

| # | Precondition | State at freeze | Recheck at each P9 gate |
|---|---|---|---|
| 1 | Clean Git, immutable commit | tagged commit; `git_dirty=false` in the last pilot manifest (`zdr-bl-…-001`). Owner files outside the frozen paths (`docs/learning/`, `docs/thesis/`, untracked `experiments/runs/pilot-p8/`) are not part of the campaign | the diff above empty; `git_dirty=false` in the first manifest of the window |
| 2 | Pinned versions and digests | §3 below; the runner records charts, providers and both workload images in every manifest | same values in the first manifest |
| 3 | Region, zones, types, capacity, profile | `us-east-1`; zones `us-east-1a`, `us-east-1b` (Terraform `azs`, NodePool requirement); batch NodePools `batch-spot` (Spot) then `batch-ondemand`, types `m6i.large`, `m5.large`, `c6i.large`; baseline `m5.large` On-Demand; profile `batch-cpu-small-v1` | quotas and Spot/On-Demand capacity read on the first day (SPEC-P9 A5) |
| 4 | UTC clock | runner preflight measures skew against the cluster and aborts above 2 s (`CLOCK_SKEW_OUT_OF_BOUND`, before `t0`); PASS in every pilot trial | automatic in every trial |
| 5 | Inventory, Budget, envelope, teardown owner | inventory `CLEAN` before each pilot window; teardown owner HoangLV with `down.sh` (one script, resumable); envelope §6 | `inventory.sh` CLEAN at the gate; Bills reading of the previous window; remaining envelope against §6 |
| 6 | Positive smoke per path | on EKS, `pilot-p8`: H1 PASS ×2, H2 PASS ×2 (one Spot pair arm `MATCHED`), H4 (M3) PASS ×3, H6 PASS ×1, suite 81/82 (the one FAIL is F1, fixed), manual batch baseline PASS (`P8-T4.2_PILOT_BASELINE_20261209.md`), pair `pilot-1` class `SPOT`. Manual RAG baseline: runbook PASS ×3 on EKS in P7 (02/12); its runner path `baseline_manual rag` is tested offline only. The fixes F1–F5 (PR #139: suite control id, `gitops/check.sh` call, request clean-up, IMDS mask, H4 observer credentials) are tested offline and have not run on EKS since | the §15.8 warm-ups run the fixed H1 and H2 paths first in their windows; P9-4 starts with one declared H4 smoke (§5); the suite and the first manual RAG baseline are the first EKS runs of their fixed paths (risk §7) |
| 7 | Timeouts, checks, exclusion codes, evidence paths | §4 below | none (frozen) |
| 8 | No open redaction finding | T12 scanner runs in every `trial.py bundle` (quarantine exit 3); F4 (IMDS address) fixed with a test in PR #139; no open finding | automatic in every bundle |

R1 least privilege is deferred (D14, owner 08/12): the campaign runs on the broad Terraform role. It is a stated limit,
not an open precondition; no IAM change happens before or during the campaign.

## 3. Components

| Component | Pin |
|---|---|
| Terraform | `= 1.16.4`; provider `hashicorp/aws` 6.67.0 (lock file) |
| EKS | Kubernetes 1.35 (`VERSION_MATRIX.md`); batch AMI `amazon-eks-node-al2023-x86_64-standard-1.35-v20261026` |
| Argo CD | v3.5.7 install manifest, SHA-256 `09bfbb90…5beb77` checked before apply |
| Charts | crossplane 2.4.3, kro 0.9.4, kyverno 3.10.0, keda 2.21.1, karpenter 1.15.3, prometheus 30.0.1, opencost 2.5.35 |
| Crossplane providers | family-aws `sha256:ea0d1ff9…5f92`, aws-s3 `sha256:4e627727…19bd`, aws-ec2 (drift lab) `sha256:260e5905…c18c` |
| Workload images | `rag-sandbox@sha256:850c77c2…5263`; `batch-training@sha256:d2bb517d…470e` |
| Recovery app image | `rag-sandbox@sha256:8db06193…b0a7` (`infra/p8-window/recovery-image.txt`) |

## 4. Experiments, timeouts and exclusion codes

Definitions are those of EXPERIMENT_PLAN 0.3.0 and `trial.py` `EXPERIMENTS`; this table only names them.

| Experiment id | Serves | Timeout (s) | Target (s) | Official sample |
|---|---|---:|---:|---:|
| `H1_RAG_PROVISIONING` | H1, H3 (RAG) | 900 | p95 ≤ 300 | 20 |
| `H2_BATCH_READINESS` | H2, H3 (batch), node scale-down | 1,800 | p95 ≤ 900 | 20 |
| `H4_DRIFT_REMEDIATION` (M3, poll 60 s, §15.1) | H4, drift detection | 600 | p95 ≤ 120 | 20 |
| `H6_RECOVERY` | H6 (RTO, RPO) | 5,400 | — (≥ 4/5) | 5 |
| `ISOLATION_SUITE` | isolation and policy pass rate | 900 | — | 1 at the campaign commit |
| `BASELINE_RAG_MANUAL` | manual interaction counts | 5,400 | — | 5 |
| `BASELINE_BATCH_MANUAL` | H5 baseline arm, manual interaction counts | 9,900 (sum of the §5.4 stops) | — | 5 |
| `H5_RESERVE_OPTIMIZED` | H5 only (reserve pairs) | 1,800 | — | 0–3 |

Exclusion codes: EXPERIMENT_PLAN §11 table (`WARMUP_NOT_OFFICIAL`, `OPERATOR_PROTOCOL_VIOLATION`,
`EVIDENCE_PIPELINE_FAILURE`, `CLOCK_SKEW_OUT_OF_BOUND`, `DUPLICATE_RUN_ID`, `WRONG_ARTIFACT_VERSION`, …) and the
runner's `SAFETY_ABORT_BEFORE_T0`. Evidence path per trial:
`experiments/runs/<campaign>/<run_id>/` with `manifest.json`, `facts.json`, `events.jsonl`, `acceptance.json`,
inventories, `hashes.sha256`, and `cost/` for H5 arms; campaign outputs from `trial.py analyze` (ledger, summary,
decisions, `pairs.csv`, `recovery.csv`, three charts, `dataset_freeze.json`). Campaign name: `campaign-v1`.

## 5. Run plan and pair mapping (§15.5, §15.6)

Trial number `n` is the runner's `N`; the run id ends in `-NNN`. Tenants by trial number: odd `tenant-a`, even
`tenant-b`. Manual baselines use `tenant-a` (runbook). Every window starts, after the platform is healthy, with one
warm-up per blueprint it measures (§15.8, `WARMUP=1`, not counted). A failed trial is followed by the next planned
trial; a replacement for an excluded trial goes to the end of its window's block with a new number and the slot's
tenant (§15.6).

| Window | Order |
|---|---|
| P9-1 (RAG) | RAG warm-up; suite ×1; H1 n=1…20; manual RAG baseline n=1…5 |
| P9-2 (batch, pairs 1–3) | batch warm-up; **pair 1**: baseline n=1 → H2 n=1; **pair 2**: H2 n=2 → baseline n=2; **pair 3**: baseline n=3 → H2 n=3; H2 n=4…10 |
| P9-3 (batch, pairs 4–5) | batch warm-up; **pair 4**: H2 n=11 → baseline n=4; **pair 5**: baseline n=5 → H2 n=12; H2 n=13…20 |
| P9-4 (labs) | drift lab and recovery lab; one declared H4 smoke (`WARMUP=1`, not counted: first EKS run of the F5 observer); H4 n=1…20; H6 n=1…5 |
| P9-R (only if triggered) | reserve pairs below |

| Pair | Kind | Optimized arm | Baseline arm | Arm order | Window |
|---|---|---|---|---|---|
| 1 | planned | H2 n=1 (`tenant-a`) | `BASELINE_BATCH_MANUAL` n=1 | baseline first | P9-2 |
| 2 | planned | H2 n=2 (`tenant-b`) | n=2 | optimized first | P9-2 |
| 3 | planned | H2 n=3 (`tenant-a`) | n=3 | baseline first | P9-2 |
| 4 | planned | H2 n=11 (`tenant-a`) | n=4 | optimized first | P9-3 |
| 5 | planned | H2 n=12 (`tenant-b`) | n=5 | baseline first | P9-3 |
| 6 | reserve | `H5_RESERVE_OPTIMIZED` n=6 (`tenant-b`) | n=6 | optimized first | P9-R |
| 7 | reserve | `H5_RESERVE_OPTIMIZED` n=7 (`tenant-a`) | n=7 | baseline first | P9-R |
| 8 | reserve | `H5_RESERVE_OPTIMIZED` n=8 (`tenant-b`) | n=8 | optimized first | P9-R |

The pair id passed to the runner is `p<k>` (`h2 <n> p<k>`; `baseline_manual <n> batch <sheet> p<k>`;
`h5_pair <n> p<k> reserve`), the same form as the pilot's `pilot-1`. Reserve trigger (§15.3): a reserve pair runs only when an earlier pair ends
`ON_DEMAND_FALLBACK` or `INCOMPLETE`, known from `capacity_type` and completion, never from a ratio. Stop: no pair runs
once five `SPOT` pairs exist, and none after pair 8. The H2 trial after a pair arm waits for that arm's cost window to
close (§15.5). This mapping never changes after a cost is seen (§7).

## 6. Window plan and priced estimate for P9

Cycle times measured in the pilot (`P8-T4.2_PILOT_20261209.md`, `P8-T4.2_PILOT_BASELINE_20261209.md`), plus margin:

| Unit | Measured | Planned |
|---|---|---|
| Gate, apply, platform | 15 + 14.5–17 + 9–9.5 min | 45 min |
| Labs (parallel with the platform) | about 14 min | 15 min (P9-4 only) |
| Warm-up per blueprint | H1 2.9, H2 12.5 min | 3 / 13 min |
| H1 | 2.9 min | 3 min |
| H2, pair arm included | 12.1–12.5 min | 13 min |
| H4 (M3) | 7.6–9.3 min | 10 min |
| H6 | 17.3 min | 18 min |
| suite (with control phase) | 11.6 + 5 min | 17 min |
| Manual batch baseline | 45.7 min | 50 min |
| Manual RAG baseline | 142–151 s measured (P7); cycle with cleanup not measured by the runner | 15 min |
| Teardown (`down.sh`) | 24.3 min | 25 min |

| Window | Trials (min) | Fixed (min) | Elapsed | Estimate, gross |
|---|---:|---:|---:|---:|
| P9-1 | 3 + 17 + 60 + 75 = 155 | 70 | 3.8 h | 1.9 USD |
| P9-2 | 13 + 3×50 + 10×13 = 293 | 70 | 6.1 h | 3.3 USD |
| P9-3 | 13 + 2×50 + 10×13 = 243 | 70 | 5.2 h | 2.8 USD |
| P9-4 | 10 + 20×10 + 5×18 = 300 | 85 | 6.4 h | 4.0 USD |
| P9-R (if triggered) | up to 3 × (50 + 13) = 189 | 70 | up to 4.3 h | up to 2.5 USD |
| **Total** | | | **21.5 h (25.8 h with P9-R)** | **12.0 USD (14.5 with P9-R)** |

Prices: stack about 0.5 USD/h (pilot -01: 1.9 USD over 3.7 h, before Bills), 0.6 USD/h with both labs; per trial
on top: baseline arm 0.064 USD, H2 Spot arm about 0.007 USD, H6 restore instance a few cents. Each window's
elapsed time stays under the 8 h rule and every window tears down in the same session.

Go/no-go: envelope 100 USD, remaining about 75 USD (Bills 08/12: about 78 USD left; minus the two pilot windows of
09/12, about 1.9 + 0.9 USD by estimate). **Proposed P9 cap 17 USD** (14.5 + about 20 %), leaving about 58 USD for P10–P11.
**Go**, subject to the Bills reading of 10/12 replacing both estimates.

## 7. Known risks carried into the campaign

- Paths fixed or added after their last EKS run (precondition 6): manual RAG baseline runner, suite control id (F1),
  H4 observer (F5). If one fails for a harness reason, the trial is `EVIDENCE_PIPELINE_FAILURE` (or
  `SAFETY_ABORT_BEFORE_T0` before `t0`), the fix is a material change, and the campaign moves to a new version
  (§12.2). The H1 and H2 fixes (F2, F3) are exercised by the warm-ups before any official trial of their window.
- H4 poll gaps (F5): the fix (one credential resolution per observation) is a likely cause, not a proven one; the
  observer now records `end_bracket_s` and `poll_call_max_s`, so the uncertainty of each H4 time is reported.
- The broad Terraform role (D14).
- MFA lasts about 45 usable minutes; each long trial (manual baseline 50 min) needs one refresh during its idle hold.

## 8. Owner approval

Owner approval: 2026-12-09, recorded at 15:15:38Z, verbatim: "Duyệt, push PR" (answer to: "Bạn duyệt bản ghi freeze
campaign-v1 để mình ghi giờ duyệt, push và mở PR?").
Tag: annotated `campaign-v1` on the merge commit of this file, created and pushed only on the owner's instruction (D15).
