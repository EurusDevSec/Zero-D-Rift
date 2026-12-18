# Zero D-Rift Workflow History

This is a concise milestone ledger, not a chat transcript.

## 2026-08-23 — Project-specific Eurus initialization

- Created a root-level project constitution and `.agent` state so sessions that
  start at the Zero D-Rift root do not load sample state from the nested framework.
- Declared `docs/de_cuong_tot_nghiep_ver3.md` the canonical implementation scope.
- Created the delivery roadmap, architecture map, learning workflow, active P1
  spec, evidence-aware Definition of Done and safe checkpoint policy.
- Replaced automatic commit/push behavior with explicit owner approval.
- Replaced the universal five-second test rule with L0–L4 verification tiers.
- Verified all required project-state pointers and validated all six local skills
  with the bundled skill validator.
- No AWS resource, infrastructure code, workload code or experiment was created.
- Git commit/push intentionally not performed by initialization.

## 2026-08-23 — P0 persisted and reusable framework removed

- Committed and pushed the self-contained root `AGENTS.md`, `.agent/` and canonical
  documentation in `52c02ce`.
- Restored proposal records unchanged under `docs/governance/` and historical
  drafts under `docs/archive/`.
- Removed the reusable framework source in `2a5e6a4`; no active project workflow
  depends on it.
- Verified local `main` equals `origin/main` with a clean working tree before the
  final P1 handoff corrections.
- Activated `SPEC-P1`; its initial governance check was subsequently closed after
  the owner confirmed the approved document lineage.

## 2026-08-23 — P1 governance lineage confirmed

- Owner confirmed that teacher feedback was incorporated in ver2 and ver3 is the
  implementation-focused optimization of ver2.
- Closed P1 Task 1 without a redundant full document comparison.
- P1 next work is Task 2: system design and architectural ADRs.

## 2026-09-25 — P1 Task 2 architecture foundation completed

- Reviewed and corrected `docs/architecture/SYSTEM_DESIGN.md` within the active
  P1 scope.
- Accepted ADR-0003 for the Terraform/OpenTofu bootstrap boundary and ADR-0004
  for the shared RDS and isolated recovery-database boundary.
- Completed owner teach-back for bootstrap ordering, single resource ownership,
  shared-RDS trade-offs, and the distinction between IRSA/IAM authorization and
  PostgreSQL privileges; recorded the learning state as `EXPLAINED`.
- Passed documentation-level L0 checks for diff whitespace, unique ADR IDs,
  accepted statuses and referenced evidence paths.
- No AWS resource or platform controller was created; the next bounded work is
  P1 Task 3, the version and compatibility matrix.

## 2026-09-28 — P1 Task 4 learning gate closed and Task 5 cost plan drafted

- Closed Task 4 owner teach-back at `EXPLAINED`: the owner separated successful
  workload identity from over-broad S3 authorization and identified STS caller,
  CloudTrail data events and policy review as required evidence.
- Created `docs/finops/COST_PLAN.md` with the canonical 100 USD envelope, dated
  AWS pricing/quota sources, Budget/TTL/GPU guardrails, daily billing loop and
  pre/post-teardown inventory contract.
- Proposed ADR-0006: no default NAT Gateway, public worker subnets with restricted
  ingress, private RDS and a no-additional-charge S3 gateway endpoint for the PoC.
- A later redacted read-only probe confirmed `us-east-1` and captured EKS/EC2/VPC/
  RDS quotas. Both G/VT On-Demand and Spot quotas are zero; credit applicability,
  exact prices and ADR approval remain open.
- No AWS resource, Budget, quota request or infrastructure mutation was performed.

## 2026-09-29 — P1 Task 5 cost/account gate closed

- Verified one enabled 100 USD Promotion credit with 100 USD remaining through
  2027-06-13; the owner's possible second guide reward remains unverified and does
  not expand the canonical 100 USD gross project envelope.
- Captured candidate `us-east-1` On-Demand prices from AWS Price List API and
  produced a 61.60 USD known planning subtotal within category guardrails.
- Accepted ADR-0006 after owner review: no default NAT Gateway, public worker
  nodes with bounded exposure, private RDS and an S3 gateway endpoint.
- Closed the Task 5 learning gate at `EXPLAINED`; owner distinguished Pod
  scale-to-zero from teardown of persistent/fixed-cost AWS resources.
- No AWS resource, Budget or quota request was created; G/VT On-Demand and Spot
  quotas remain zero for the future GPU campaign.

## 2026-09-29 — P1 Task 6 experiment contract closed

- Approved experiment contract v0.1.0 with H1–H6 boundaries, reproducible manual
  baselines, event and timeout rules, retained failures, registered exclusions,
  data schemas and campaign-freeze requirements.
- Parsed one dry manifest marked `SYNTHETIC`, `official=false` and `EXCLUDED`; it
  is schema evidence only and cannot enter official metrics.
- Closed the learning gate at `EXPLAINED`: the owner distinguished real post-`t0`
  system outcomes from invalid measurements and explained why rules must be
  frozen before results to prevent biased exclusions.
- No observed trial or AWS resource was created. A later campaign freeze and
  runtime evidence remain required; active work moves to P1 Task 7.

## 2026-09-29 — P1 closed; P2 bootstrap spec drafted

- Completed the P1 cross-document review against ver3 and corrected stale status
  references for ADR-0005/0006, Region/cost evidence and the Task 6 evidence contract.
- Closed Task 7 teach-back at `EXPLAINED`, not mastered: the owner diagnosed
  reconciliation/AWS boundaries, IRSA trust versus permission and soft-isolation
  limits; hands-on gaps remain assigned to P2-P5 micro-labs.
- Created `.agent/specs/SPEC-P2_REPRODUCIBLE_EKS_BOOTSTRAP.md` as
  `DRAFT_FOR_OWNER_APPROVAL`, with a zero-cost Terraform state micro-lab before
  any explicitly approved EKS apply and a mandatory teardown/orphan audit.
- Recorded that the original schedule has slipped and must be rebaselined during
  P2 Task 1 without weakening acceptance criteria.
- No local cluster, platform controller, IAM policy or paid AWS resource was created.

## 2026-09-30 — NCKH proposal checkpointed; active work returned to P2

- Owner reported that the advisor agreed to supervise the separate NCKH
  derivative as a Category-B, 12-month project requiring a TDMU journal article
  before acceptance. Administrative approval remains independently unverified.
- Kept the NCKH contribution separate from the graduation-project implementation:
  it studies Evidence-Graph-based Failure Localization over the RAGSandbox
  provisioning path and does not expand the active P2 implementation scope.
- Prepared the formal proposal draft with research motivation, objectives,
  related work, scope, method, 12-month schedule, products and 10,000,000-VND
  Category-B ceiling. Personal administrative identifiers remain outside the
  shared handoff context.
- A final source audit confirmed that all eleven cited works exist, but returned
  `PARTIAL`: two author initials and two paper characterizations need correction;
  one Kubernetes-configuration claim needs a direct source; and the controlled-
  experiment methodology should receive an additional reference.
- Resumed Phase 2 at Task 1. SPEC-P2 remains `DRAFT_FOR_OWNER_APPROVAL`; no tool,
  schedule, identity, state backend, cost window or AWS apply was approved.
- No AWS resource, local cluster, controller, IAM policy, Budget or quota request
  was created. No Git staging, commit or push was performed.

## 2026-10-01 — Adaptive context governance installed

- Replaced fixed, broad session hydration with a progressive working-set model:
  `Select -> Expand -> Work -> Verify -> Classify -> Contract`.
- Contracted active context into a current-decision index and removed embedded
  Git truth, completed-task narration and duplicated canonical detail.
- Added a concise current learning view, kept detailed learning/history on demand
  and updated all six project skills to follow the same lifecycle.
- Added `.agent/scripts/check-context.ps1`; the context packet and all six skills
  passed their local structural validators after the change.
- P2 remains at Task 1 and `DRAFT_FOR_OWNER_APPROVAL`. This workflow change did
  not authorize AWS work, advance implementation evidence, commit or push.

## Archived from active_context on 2026-12-07 (P4 to P8-T1 chronology)


P5 done 26/11 (audit `docs/evidence/p5/P5_ACCEPTANCE_AUDIT_20261125.md`):
Codex APPROVE, teach-back 8/8, delayed inventory CLEAN, Bills gross November
1.62 USD account-wide (P5 about 0.89 USD, cap 4). Linear DRF-69/71/72 Done.

P6 started 25/11 (owner: "mai là xong phase 6"). Owner rebaseline recorded as
SPEC-P6 D13 and ROADMAP "Rebaseline 25/11": P6 25–26/11 (overflow 27/11), P7
27–28/11, P8 29/11–01/12 (freeze), P9 02–07/12, P10 08–11/12, P11 12–14/12;
Linear milestone targets match. SPEC-P6 (Fable draft, CPU per ADR-0009, one L3
window): Codex four rounds, APPROVE at `fdedcac` (SPEC §9.3); owner approved
D1–D14 on 25/11 ("duyệt"); PR #90 merged (`5bf1ce3`).
Linear: DRF-73 (T1), DRF-74 → 75/76 (T2), DRF-77 (T3), DRF-78 → 79/80/81 (T4);
DRF-19/20 cancelled. Runbooks `docs/runbooks/P6_L2_KIND_KEDA.md` and
`docs/runbooks/P6_L3_WINDOW.md` are plans until the code of T2/T3 exists.
P6-T1 done 25/11 (`docs/evidence/p6/P6-T1_PINS_20261125.md`): digests, prices,
KEDA needs only `GetQueueAttributes`, Karpenter policy without IAM writes; D12
S3 substitute is Adobe S3Mock (MinIO archived); ver3 §15.3 C1 change note.
P6-T2.1, T2.2 (PR #94), T3 (PR #93) and T4.1 (PR #96) merged 26/11 after
Codex rounds 1-4 (APPROVE at `58c9982`, `P6_CODEX_REVIEW_REQUEST_20261125.md`);
suite rerun on kind from main `c7b3210`: RESULT PASS, 8 PASS + 6
SKIPPED_NEEDS_EKS (PR #97). Linear DRF-77, DRF-79 Done.
L3 window `P6-L3-20261126-01` ran 26/11 (`docs/evidence/p6/P6-T4.2_L3_WINDOW_20261126.md`):
suite 14/14 PASS on EKS, tenant-a on Spot, tenant-b on On-Demand, 96 destroyed,
inventory CLEAN; P6 gross about 0.77 USD (Bills 27/11). PR #105 (IAM check fix)
merged in the window. Spot service-linked role kept on purpose (A11).
27/11: delayed inventory CLEAN; PRs #106 (P1g), #107 (evidence, runbook, S2
retry gate) and #108 (access-entry ordering) merged, `main` `e59648e`; Codex
post-window review three rounds, APPROVE at `a6cc55a`; DRF-80 Done.
T4.3 audit `docs/evidence/p6/P6_ACCEPTANCE_AUDIT_20261127.md`: technically
accepted (8/9 scenarios, 1 partial: `jobs=1` after request cleanup), P6 **not
complete** until the owner's teach-back on SPEC-P6 §7 and the learning gate.
28/11: teach-back SPEC-P6 §7 done (`docs/evidence/p6/P6-T4.3_TEACHBACK_20261128.md`,
8/8 after hints, Q6 met on re-ask); owner closed the P6 gate with recorded gaps
(SQS, KEDA, checkpointing `EXPLAINED` only) and accepted audit §3.1 as a limit.
DRF-81 Done on merge. School dates fixed by the advisor on 28/11: product and
report complete by 09/12, defense 30/12. Owner keeps full scope: P7 28/11 (local;
its L3 part joins the P8 window), P8 29/11, P9 30/11–02/12, report 03–09/12.
Next: ROADMAP and Linear rebaseline, then SPEC-P7 and P7 local work.
28/11 (later): ROADMAP rebaseline 28/11 and Linear P7 created (DRF-82 T1, DRF-83 → 85/86 T2,
DRF-87 T3, DRF-88 T4, DRF-84 → 89/90 T5; DRF-21/22 cancelled). SPEC-P7 approved (D1–D13).
PR #110 (branch `hoang/drf-21-p7-contract`): Prometheus 30.0.1 and OpenCost 2.5.35 apps
(31.0.0 rejected, tgz ≠ index digest), check.sh rule 24 with guard cases, kind smoke PASS
(`P7-T2.1_*`), `export_metrics.sh` with redaction and kind dry run (`P7-T2.2_*`), cost contract
`docs/finops/COST_MEASUREMENT.md` v1.0.0, `cost_calc.py`, `collect_timeline.sh`, ledger, profile
`batch-cpu-small-v1` locked, baseline runbooks (PLAN) (`P7-T3-T4_LOCAL_20261128.md`); 27
SYNTHETIC tests in CI. D8a approved by the owner 28/11 (RAG baseline runs the image's
own bootstrap by hand). Open for the owner: T1 micro-lab (hand pair), merge PR #110. Before 29/11: P8 SPEC, joint window request,
`window.sh` run-id prefix for the joint window. No AWS today.
02/12: the 29/11 window did not run (owner away). PR #110 merged at `3b56937`; DRF-83, 85–88 Done.
Owner keeps full scope (P8, P9 not cut) and chose a **standalone P7 window** now instead of waiting
for P8. Owner skipped the T1 micro-lab (`SKIPPED_BY_OWNER_20261202`): SPEC-P7 §8 hand-computation
condition open, learning status not raised. Window prep: `window.sh` P4 accepts P4–P7, P6
`window.sh` and `batch-suite.sh` accept P6–P7 run ids; batch baseline reads the queue from
`batch-config`; request `docs/runbooks/P7_L3_WINDOW.md` (≈ 2,5 USD, proposed cap 3,5 USD
replacing D12, needs owner approval). Next: owner approves RunId, start time and cap; Claude
drafts PR W1/W2 (tenant-a batch on/off), T−30 gate. P8 SPEC still pending after the window.
02/12 (later): window `P7-L3-20261202-01` ran (`docs/evidence/p7/P7-T5.1_L3_WINDOW_20261202.md`). Apply 96, OpenCost
idle 15 min, smoke PASS (Spot 426 s, 0.005295 USD computed), RAG baselines 142/151/149 s PASS, batch baseline PASS
(On-Demand 3262 s, 0.088935 USD computed, 31 interactions with 3 runbook bugs), export 19 files hashed. PRs #115, #116
merged in the window. Destroy 1 interrupted (laptop slept, DNS lost, 67 destroyed); recovered with force-unlock of its own
lock and `state push errored.tfstate`; destroy 2 `28 destroyed` 09:55:57Z; inventory CLEAN 09:57Z. Next: delayed
inventory and owner Bills 03/12, runbook-fix PR merge, P7 audit + Codex (DRF-90), teach-back incl. SPEC-P7 §8 hand pair.

02/12 (night): P8-T1 contract merged (PR #126 EXPERIMENT_PLAN 0.3.0 (c)–(i) approved; PR #127 ADR-0010 keeps option A).
DRF-93 P8-T2 A/B local on branch `hoang/drf-93-p8-t2-drift-lab` (`docs/evidence/p8/P8-T2_LOCAL_20261202.md`): module
`drift-lab`, `gitops/drift-lab`, rule 25, check 22, `mutate.sh`/`observe.sh`, runbook `docs/runbooks/P8_SG_DRIFT.md`
for window 03/12 with the (a)–(b) stop point. Next: PR merge, owner MFA refresh and P7 delayed inventory 03/12, then
the window 03/12 request (not approved yet).

## Milestones 2026-12-07 to 2026-12-17 (one line each)

- 07/12: P8 drift and recovery labs passed on EKS; ADR-0010 accepted (M1 is not corrected). Cost incident 05–07/12 recorded
  (`docs/evidence/p8/P8_L3_WINDOW_20261207.md`).
- 09/12: campaign frozen, tag `campaign-v1`; addenda tags `campaign-v1.1` to `campaign-v1.3` followed on 10/12.
- 10–13/12: P9 official campaign in six windows, every window `CLEAN`, 93 trials attempted.
- 14/12: dataset frozen, tag `dataset-v1`; H1–H6 PASS; P9 audit and independent review done
  (`docs/evidence/p9/P9_ACCEPTANCE_AUDIT_20261214.md`).
- 14/12: combined P7–P9 teach-back (`docs/evidence/p9/P9-T6_TEACHBACK_P7-P9_20261214.md`); P7, P8 and P9 closed.
- 16/12: SPEC-P10 approved and merged (PR #166); full report with Chapters 5 and 6 completed as version 3.
- 17/12: the advisor returned version 3 with 8 comments, mostly about form.
