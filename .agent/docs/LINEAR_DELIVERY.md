# Linear delivery routing — Zero D-Rift

Setup date: 2026-10-29, Asia/Saigon. This is a routing/source index, not a live
status mirror or a second roadmap.

## Open the tracker

- Workspace: Zero Door / zero-door.
- Team: Zero D-Rift / DRF.
- Project: [Zero D-Rift — Triển khai và bảo vệ đồ án](https://linear.app/zero-door/project/zero-d-rift-trien-khai-va-bao-ve-djo-an-0c6bb6af5f0d).
- Team board: https://linear.app/zero-door/team/DRF/all
- Linear milestones use the repository's own phase IDs and names, P2-P11.
  There is no additional milestone numbering or mapping to remember.
- Owner/lead: the verified workspace profile Lê Văn Hoàng. Agents are not human
  assignees; they coordinate within the issue and the owner's authority.
- Project working start 29/10, target 02/12/2026. Exact school submission/defense
  dates UNCONFIRMED. Baseline 8 h/day; up to 10 is optional reserve. Live working
  issue dates/status are in Linear; canonical baseline and rebaseline rules are
  [ver3 section 12](../../docs/de_cuong_tot_nghiep_ver3.md).
- Uncommitted workflow/schedule changes are local until separately authorized
  publication. Existing GitHub branch links may show the preceding revision.

## Read sources in this order

1. [AGENTS](../../AGENTS.md), [main workflow](../workflows/main-workflow.md) and
   [active context](../workflows/active_context.md); Claude starts [CLAUDE](../../CLAUDE.md).
2. [Canonical ver3](../../docs/de_cuong_tot_nghiep_ver3.md): scope/architecture
   sections 5-6, measurement/AC 8-10, cost 11, schedule/gates 12, delivery 13-15.
3. [Derived roadmap](ROADMAP.md), then the active phase SPEC named in the active
   context (P2–P4 are detailed under `../specs/`).
4. [Experiment contract](../../docs/experiments/EXPERIMENT_PLAN.md) and
   [cost/teardown contract](../../docs/finops/COST_PLAN.md), plus task-required ADRs.
5. Live Linear issue body/AC/dependencies/authority and actual evidence, not a
   historical status in this index. Reconcile conflicts before implementation.

## Issue-source mapping

Issue numbers below are returned Linear identities, not a new repository counter.
On 02/12/2026 the owner cancelled every remaining outline issue (P8–P11). A phase
has Linear issues only once its SPEC is approved; they are created by the phase
gate checklist below.

Task codes (from P4): a phase SPEC numbers its work `P<phase>-T<task>` for a parent
task and `P<phase>-T<task>.<n>` for a sub-task, and every Linear title starts with
that code. Read the hierarchy from the code, not from the `DRF-` number. When a
phase is split, create each parent just before its sub-tasks so the numbers run
in the same order as the codes. Keep a phase small: a sub-task is one PR or one
lab session of up to about a day, with lettered parts inside it, not more issues.

| Linear issue | Phase | Governing source / outcome |
|---|---|---|
| [DRF-1](https://linear.app/zero-door/issue/DRF-1/delivery-tracking-linear-va-workflow-codex-claude-dung-chung) | P2 | Delivery tracking: Linear và workflow Codex–Claude dùng chung — shared workflow / ver3 §12 |
| [DRF-2](https://linear.app/zero-door/issue/DRF-2/bootstrap-decisions-ghi-nhan-closure-p2-t1-cung-l3-blockers) | P2 | Bootstrap decisions: ghi nhận closure P2-T1 cùng L3 blockers — SPEC-P2 Task 1 / historical Phase1 closure |
| [DRF-3](https://linear.app/zero-door/issue/DRF-3/terraform-cli-cai-va-xac-minh-exact-pin-1164) | P2 | Terraform CLI: cài và xác minh exact pin 1.16.4 — SPEC-P2 Tasks 1-2 / separate install authority |
| [DRF-4](https://linear.app/zero-door/issue/DRF-4/terraform-state-hoan-thanh-lab-local-va-giai-thich-dependency) | P2 | Terraform state: hoàn thành lab local và giải thích dependency — SPEC-P2 Task 2 |
| [DRF-5](https://linear.app/zero-door/issue/DRF-5/bootstrap-access-mfa-temporary-session-va-recovery-djuoc-kiem-chung) | P2 | Bootstrap access: MFA, temporary session và recovery được kiểm chứng — ADR-0007 / COST_PLAN §7.4 |
| [DRF-6](https://linear.app/zero-door/issue/DRF-6/terraform-backend-foundation-s3-bao-ve-state-va-locking) | P2 | Terraform backend: foundation S3 bảo vệ state và locking — ADR-0007 / COST_PLAN §7.4 |
| [DRF-7](https://linear.app/zero-door/issue/DRF-7/terraform-root-version-locks-variables-va-static-checks) | P2 | Terraform root: version locks, variables và static checks — SPEC-P2 Task 3 |
| [DRF-8](https://linear.app/zero-door/issue/DRF-8/bootstrap-network-vpc-va-s3-endpoint-khong-co-nat-mac-djinh) | P2 | Bootstrap network: VPC và S3 endpoint không có NAT mặc định — SPEC-P2 Task 4 |
| [DRF-9](https://linear.app/zero-door/issue/DRF-9/eks-bootstrap-al2023-oidc-va-explicit-access-entries) | P2 | EKS bootstrap: AL2023, OIDC và explicit access entries — SPEC-P2 Task 5 |
| [DRF-10](https://linear.app/zero-door/issue/DRF-10/bootstrap-gate-budget-runbook-va-exact-priced-plan-san-sang-duyet) | P2 | Bootstrap gate: Budget, runbook và exact priced plan sẵn sàng duyệt — SPEC-P2 Task 6 |
| [DRF-11](https://linear.app/zero-door/issue/DRF-11/eks-runtime-create-va-smoke-test-trong-approved-aws-window) | P2 | EKS runtime: create và smoke test trong approved AWS window — SPEC-P2 Task 7 |
| [DRF-12](https://linear.app/zero-door/issue/DRF-12/bootstrap-cleanup-idempotency-destroy-va-orphan-inventory) | P2 | Bootstrap cleanup: idempotency, destroy và orphan inventory — SPEC-P2 Task 8 |
| [DRF-13](https://linear.app/zero-door/issue/DRF-13/p2-acceptance-review-evidence-owner-giai-thich-va-mo-gate-p3) | P2 | P2 acceptance: review evidence, owner giải thích và mở gate P3 — SPEC-P2 Task 9 |
| [DRF-14](https://linear.app/zero-door/issue/DRF-14/platform-contract-pin-controllers-va-duyet-spec-p3) | P3 | Platform contract: pin controllers và duyệt SPEC-P3 — ver3/current experiment contract; future SPEC pending |
| [DRF-15](https://linear.app/zero-door/issue/DRF-15/resource-graph-mot-cr-tao-s3-va-deployment-on-djinh) | P3 | Resource graph: một CR tạo S3 và Deployment ổn định — ver3/current experiment contract; future SPEC pending |
| DRF-16, DRF-17 | P4 | Outline issues, cancelled as superseded on 14/11/2026; replaced by the four P4-T tasks below |
| [DRF-40](https://linear.app/zero-door/issue/DRF-40) | P4 | P4-T1 — Hợp đồng P4: SPEC, quyết định, pin và ADR-0008; SPEC-P4 §5, no sub-tasks |
| [DRF-44](https://linear.app/zero-door/issue/DRF-44) | P4 | P4-T2 — Shared service: RDS PostgreSQL/pgvector và ranh giới credential; sub-tasks DRF-45, DRF-46 |
| [DRF-49](https://linear.app/zero-door/issue/DRF-49) | P4 | P4-T3 — RAGSandbox: một request tạo môi trường dùng được; sub-tasks DRF-50, DRF-51 |
| [DRF-55](https://linear.app/zero-door/issue/DRF-55) | P4 | P4-T4 — Window L3 trên EKS và nghiệm thu P4; sub-tasks DRF-56, DRF-57 |
| DRF-41..43, 47, 48, 52..54, 58..63 | P4 | Cancelled 14/11/2026 as merged when P4 went from 24 to 10 issues (SPEC-P4 §9.3) |
| DRF-18 | P5 | Outline issue, cancelled as superseded on 22/11/2026; replaced by the four P5-T tasks below |
| [DRF-64](https://linear.app/zero-door/issue/DRF-64) | P5 | P5-T1 — Hợp đồng P5: quyết định D1–D12, pin Kyverno và VPC CNI; SPEC-P5 §5, no sub-tasks |
| [DRF-65](https://linear.app/zero-door/issue/DRF-65) | P5 | P5-T2 — Baseline namespace và admission; sub-tasks DRF-66 (T2.1), DRF-67 (T2.2) |
| [DRF-68](https://linear.app/zero-door/issue/DRF-68) | P5 | P5-T3 — Network isolation: VPC CNI và NetworkPolicy; no sub-tasks |
| [DRF-69](https://linear.app/zero-door/issue/DRF-69) | P5 | P5-T4 — Isolation suite, window L3 và nghiệm thu P5; sub-tasks DRF-70 (T4.1), DRF-71 (T4.2), DRF-72 (T4.3) |
| DRF-19, DRF-20 | P6 | Outline issues, cancelled as superseded on 25/11/2026; replaced by the four P6-T tasks below (SPEC-P6 §9.4, CPU per ADR-0009) |
| [DRF-73](https://linear.app/zero-door/issue/DRF-73) | P6 | P6-T1 — Hợp đồng P6: quyết định D1–D14, pin KEDA/Karpenter, giá; no sub-tasks |
| [DRF-74](https://linear.app/zero-door/issue/DRF-74) | P6 | P6-T2 — Workload và đường request batch; sub-tasks DRF-75 (T2.1), DRF-76 (T2.2) |
| [DRF-77](https://linear.app/zero-door/issue/DRF-77) | P6 | P6-T3 — Terraform: batch platform và Karpenter; no sub-tasks |
| [DRF-78](https://linear.app/zero-door/issue/DRF-78) | P6 | P6-T4 — Batch suite, window L3 và nghiệm thu P6; sub-tasks DRF-79 (T4.1), DRF-80 (T4.2), DRF-81 (T4.3) |
| DRF-21, DRF-22 | P7 | Outline issues, cancelled as superseded on 28/11/2026; replaced by the P7-T tasks below (row added late, 02/12) |
| [DRF-82](https://linear.app/zero-door/issue/DRF-82) | P7 | P7-T1 — Hợp đồng P7: SPEC, D1–D13, pin, micro-lab tính tay; no sub-tasks |
| [DRF-83](https://linear.app/zero-door/issue/DRF-83) | P7 | P7-T2 — Metrics stack Prometheus và OpenCost; sub-tasks DRF-85 (T2.1), DRF-86 (T2.2) |
| [DRF-87](https://linear.app/zero-door/issue/DRF-87) | P7 | P7-T3 — Hợp đồng chi phí, timeline node, máy tính chi phí, sổ chi phí; no sub-tasks |
| [DRF-88](https://linear.app/zero-door/issue/DRF-88) | P7 | P7-T4 — Runbook baseline làm tay và profile `batch-cpu-small-v1`; no sub-tasks |
| [DRF-84](https://linear.app/zero-door/issue/DRF-84) | P7 | P7-T5 — L3 của P7 và nghiệm thu; sub-tasks DRF-89 (T5.1), DRF-90 (T5.2) |
| DRF-23, DRF-24, DRF-25 | P8 | Outline issues, cancelled as superseded on 02/12/2026; replaced by the P8-T tasks below (SPEC-P8 §5) |
| [DRF-91](https://linear.app/zero-door/issue/DRF-91) | P8 | P8-T0 — Phần P7 mang sang: kịch bản 1 SPEC-P7 trên EKS; no sub-tasks |
| [DRF-92](https://linear.app/zero-door/issue/DRF-92) | P8 | P8-T1 — Hợp đồng P8: SPEC, D1–D17, pin, drift spike, ADR, contract 0.3.0; no sub-tasks |
| [DRF-93](https://linear.app/zero-door/issue/DRF-93) | P8 | P8-T2 — Security Group remediation; no sub-tasks |
| [DRF-94](https://linear.app/zero-door/issue/DRF-94) | P8 | P8-T3 — RDS data recovery; sub-tasks DRF-95 (T3.1), DRF-96 (T3.2) |
| [DRF-97](https://linear.app/zero-door/issue/DRF-97) | P8 | P8-T4 — Harness, pilot và freeze; sub-tasks DRF-98 (T4.1), DRF-99 (T4.2), DRF-100 (T4.3) |
| [DRF-101](https://linear.app/zero-door/issue/DRF-101) | P8 | P8-T5 — Nghiệm thu P8 |
| DRF-26, DRF-27, DRF-28 | P9 | Outline issues, cancelled 02/12/2026; marked superseded 10/12 by the P9-T tasks below (SPEC-P9 approved 10/12) |
| [DRF-102](https://linear.app/zero-door/issue/DRF-102) | P9 | P9-T1 — Hợp đồng P9: SPEC, D1–D16, runbook window và cổng chiến dịch; no sub-tasks |
| [DRF-103](https://linear.app/zero-door/issue/DRF-103) | P9 | P9-T2 — Window P9-1: RAG (H1 ×20, suite, RAG gõ tay ×5, includeIdle); no sub-tasks |
| [DRF-104](https://linear.app/zero-door/issue/DRF-104) | P9 | P9-T3 — Window batch: H2 ×20, scale-down và cặp H5; sub-tasks DRF-105 (T3.1, P9-2), DRF-106 (T3.2, P9-3), DRF-107 (T3.3, P9-R if triggered) |
| [DRF-108](https://linear.app/zero-door/issue/DRF-108) | P9 | P9-T4 — Window P9-4: H4 ×20 (M3) và H6 ×5; no sub-tasks |
| [DRF-109](https://linear.app/zero-door/issue/DRF-109) | P9 | P9-T5 — Analysis, Bills append và chốt dataset (12/12); no sub-tasks |
| [DRF-110](https://linear.app/zero-door/issue/DRF-110) | P9 | P9-T6 — Nghiệm thu P9: evidence, review độc lập, teach-back P7–P9 |
| DRF-29, DRF-30, DRF-31 | P10 | Outline issues, cancelled 02/12/2026; marked superseded 16/12 by the P10-T tasks below (SPEC-P10 approved 16/12) |
| [DRF-111](https://linear.app/zero-door/issue/DRF-111) | P10 | P10-T1 — Hợp đồng P10: SPEC, D1–D15, công cụ dựng và file trạng thái; no sub-tasks |
| [DRF-112](https://linear.app/zero-door/issue/DRF-112) | P10 | P10-T2 — Bảng số liệu từ dataset-v1 và Chương 5; no sub-tasks |
| [DRF-113](https://linear.app/zero-door/issue/DRF-113) | P10 | P10-T3 — Chương 6 và rà toàn quyển; no sub-tasks |
| [DRF-114](https://linear.app/zero-door/issue/DRF-114) | P10 | P10-T4 — Slide bảo vệ; no sub-tasks |
| [DRF-115](https://linear.app/zero-door/issue/DRF-115) | P10 | P10-T5 — Video demo khoảng 5 phút; no sub-tasks |
| [DRF-116](https://linear.app/zero-door/issue/DRF-116) | P10 | P10-T6 — Audit trước khi nộp và review độc lập; no sub-tasks |
| [DRF-117](https://linear.app/zero-door/issue/DRF-117) | P10 | P10-T7 — Hồ sơ Viện, upload (hạn 19/12) và teach-back; no sub-tasks |
| DRF-32, DRF-33 | P11 | Outline issues, cancelled by the owner on 02/12/2026 before their gate; outcomes stay in ver3 §12 and ROADMAP; P11-T issues are created at the SPEC-P11 approval |

## Phase gate checklist (run when the owner approves a phase SPEC)

Trigger: the owner approves a phase SPEC (its status becomes `APPROVED_*`). Run
this in the same turn, before building anything and before any other report. A
missed split happened at P8 (02/12/2026): the SPEC was approved and the PR made
ready, but the issues were not split until the owner noticed.

1. Create one Linear issue per `P<phase>-T<n>` of the SPEC §5, parent before its
   sub-tasks, titles starting with the code; body: result, tasks, done-when,
   authority (same shape as P7-T3). Milestone = the phase; labels Feature, plus
   approval-required for AWS windows; blocking relations only for real
   prerequisites.
2. Move the issue that holds the SPEC PR to In Review and attach the PR; every
   other new issue starts in Backlog (Todo only when its execution authority is
   ready).
3. Cancel any outline issue of that phase as superseded, with a NOTE at the top
   naming the new issues; keep the old body.
4. Update the SPEC header `linear:` line and the mapping table below.
5. End-of-day comment on the active issue: observed result, remaining estimate,
   blocker and unblock action, evidence link.
6. Status moves on the issues being worked follow the work: In Progress when it
   starts, In Review when its PR opens, Done only after owner acceptance.

Creating and cancelling issues at a gate is part of the approved phase contract;
it does not need a second approval. Any other Linear write (dates, other teams,
settings) still asks the owner.

## Workflow and acceptance

Use existing team statuses: Backlog -> Todo -> In Progress -> In Review -> Done.
Do not change team-wide settings or create cycles/initiatives just for this setup.

- Backlog: prerequisites, decisions, authority or current-phase SPEC unresolved.
- Todo: bounded outcome/AC/file allowlist, dependencies and execution authority
  all ready. A source label READY_NOT_STARTED does not waive permission gates.
- In Progress: one active implementation issue; implementer records a work claim.
  The second agent reviews/researches or works on disjoint authorized outputs.
- In Review: candidate, verification results, evidence, gaps and reviewer handoff.
- Done: required AC/evidence and owner acceptance recorded. Do not auto-close from
  agent output or dates. Merge is not imposed for every documentation/local issue;
  official campaign freeze still requires immutable revision and separate Git
  publication authority. Historical closure keeps its actual provenance.
- Labels: reuse Feature/Improvement/Bug; team-local approval-required,
  contract-pending and blocked explain readiness, not a new status system.
- Blocking relations represent actual prerequisites. Report outline/runbooks/video
  may be prepared early; finalization requires final dataset/audit evidence.
- Native estimate scale/cycles were not configured. Planning hours in issue bodies
  are estimates/shared phase budgets, not observed durations or Linear points.

## Daily owner and agent loop

Choose one result and work in 15-60 minute subtasks. Include focused learning,
checks, evidence and cleanup within 8 h; use the optional extra 2 h for recovery.
End day: observed result, remaining estimate, blocker/unblock action and evidence
link on the live issue. Rebaseline at a missed gate, never reduce trials/AC.

Before editing, record issue, actor/session, revision/dirty paths, outcome and
file allowlist; one writer per overlapping file/resource. Handoff candidate,
diff/evidence, findings/learning gaps, authority and next step. See the main
workflow for Codex/Claude roles. If Claude lacks Linear, provide a dated issue
snapshot and mark remote state unverified; do not pretend a status was updated.

## Current execution boundary

Setup does not authorize Terraform installation or lab execution, IAM/MFA/backend
or Budget mutations, quota requests, AWS apply, commit/push or spending changes.
Next execution candidate is [DRF-3](https://linear.app/zero-door/issue/DRF-3/terraform-cli-cai-va-xac-minh-exact-pin-1164):
obtain separate exact CLI install/verification authority, then
[DRF-4](https://linear.app/zero-door/issue/DRF-4/terraform-state-hoan-thanh-lab-local-va-giai-thich-dependency) for separately
authorized local-only terraform_data lab. Task 1 closure remains historical
COMPLETE_WITH_L3_BLOCKERS; no AWS/bootstrap runtime or new owner learning evidence
was produced by tracker setup.

The 05/10 candidate AWS window is expired. Refresh identity/MFA/recovery, prices,
spend/credit/EBS exposure, quotas, physical backend/Budget and reviewed plan before
a newly approved window. P6 runs on CPU nodes (ADR-0009); Spot capacity may delay a run; no request is authorized
by a target date. Backend 03/11 review/checkpoint is conditional on actual
existence/inventory, never automatic deletion. Independent tested recovery login
is required before L3; a second human remains optional SHOULD for single-owner PoC.
