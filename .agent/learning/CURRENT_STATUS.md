---
as_of: 2026-12-17
active_phase: P10
active_task: P10 report, slides, video and dossier (DRF-111 to DRF-117)
task_status: P10_IN_PROGRESS (P7, P8 and P9 gates closed 14/12)
history: .agent/learning/LEARNING_LOG.md
---

# Current Learning Status

This is the concise coaching view for new sessions. Detailed dated evidence stays
in `LEARNING_LOG.md`; this file must not invent mastery from generated artifacts.

## Demonstrated level

| Area | Current evidence level | What the owner can presently explain |
|---|---|---|
| System architecture and reconciliation boundaries | `EXPLAINED` | Terraform bootstrap, Argo sync, kro composition, Kubernetes/Crossplane reconciliation and `Synced != Ready` |
| IAM/IRSA and tenant boundaries | `EXPLAINED` | STS trust versus service permission and why namespace tenancy remains soft isolation |
| Cost, quota and experiment guardrails | `EXPLAINED` | Fixed AWS cost, no-default-NAT PoC trade-off, teardown inventory and retained failed trials |
| Terraform applied use | `PRACTICED` + `EXPLAINED` (05/11/2026) | Local `terraform_data` lab with predictions (dependency order, NOOP/exit code, update vs replace); one L3 EKS create/verify/destroy window; own-words answers to SPEC-P2 §7 (state sensitivity, no-NAT trade-off, failure localization, NOOP limits, teardown inventory). Gaps: losing state and plaintext secrets in state; ECR API still needs Internet without interface endpoints |
| Argo CD, kro, Crossplane | `PRACTICED` + `EXPLAINED` (14/11/2026), with a provenance limit | Kind lab parts 0–7 run by the owner. SPEC-P3 §7: Git → Argo (tracking-id) → kro renders the RGD into the MR → provider via IRSA; Argo green means only cluster = Git; selfHeal vs prune through Git and `managementPolicies: "*"`; DRC → SA → EKS webhook → STS and trust/permission layers; provider removed before MRs leaves finalizers and orphans; Terraform owns the role, Crossplane the bucket. Limit: Q3–Q6 were a pasted block close to Claude's wording; re-ask Q3–Q5 orally at P11 |
| P4 RAGSandbox: IRSA workload, secret flow, PostgreSQL credential tiers | `PRACTICED` + `EXPLAINED` (22/11/2026) | kind graph lab and two EKS micro-labs; the owner kept the `sts` line. Typed answers, no hints: the bucket waits for bootstrap through a graph reference; retry is `bootstrapAttempt` in Git; `db-init` is idempotent. Two transfer cases (a leaked sandbox password, a Secret committed to GitOps) were derived correctly. Gaps: RDS ingress is the node SG only; Secrets Manager force delete; `ALTER ROLE` keeps open sessions; no branch protection; `propagationPolicy` unverified |
| P5 tenant guardrails: RBAC, Pod Security, NetworkPolicy, quota/LimitRange, AppProject, Kyverno | `PRACTICED` + `EXPLAINED` (25/11/2026) | Kind labs 24/11 and EKS micro-lab 25/11 typed by the owner, no predictions. SPEC-P5 §7 teach-back 7/7 plus a quota question, typed answers with a hint line per question: Pod Security owns `hostNetwork` and Kyverno has no rule for it; NetworkPolicy not programmed (PolicyEndpoint) versus written wrong; 443 stays open because NetworkPolicy knows only IP and port, IAM decides what a reached API allows; impersonation tests authorization, not login (D1); Kyverno scale-to-zero fails open, unreachable fails closed, platform namespaces outside the selector, orphan webhooks (G2); any Pod in a namespace can use any SA there, so platform SAs stay in `zdr-platform`; shared RDS, nodes and platform keep isolation soft; LimitRange per container versus quota per namespace. Gaps: a→b also needs tenant-a egress checked; the 443 rule also excludes the VPC range; when `zdr-require-resources` matters not yet in own words |
| P6 batch: SQS semantics, KEDA ScaledJob, Karpenter NodePool, Spot, checkpointing | Karpenter `PRACTICED` + `EXPLAINED`; SQS, KEDA, checkpointing `EXPLAINED` only (28/11/2026) | EKS micro-lab M1, M2, M4 typed by the owner (no predictions; M3, M5 not done). SPEC-P6 §7 teach-back 8/8 with hints: chain message → KEDA (needs IAM) → Job → Pending → NodeClaim → node Ready; delete the message last, DLQ after 3 receives; taint/toleration/nodeSelector and why batch nodes are separate; SIGTERM writes the checkpoint and leaves the message; stacked guards, AWS quota is the only AWS-enforced one; fixed cost when Pods are at zero (failed first, met on re-ask); short runs save a larger share; return nodes before removing Karpenter. Corrected in the session: checkpoint is in S3 not in the message; system nodes are On-Demand; order q → s → p → r. Gaps: no owner lab for SQS, KEDA or checkpointing; several answers paraphrased Claude's explanation, re-ask 2a, 3b, 4, 7, 8 |
| P7 cost: computing a run's cost, OpenCost allocation, baseline method | `PRACTICED` + `EXPLAINED` (14/12/2026) | The owner typed all 12 baselines and computed runs by hand, matching the calculator. Teach-back met after re-asks and a recheck without hints. Gaps: forgot the system nodes in the fixed cost at zero Pods; mixes "optional stopping" with choosing conditions after seeing results |
| P8 reconcile ownership, RTO and RPO, snapshot recovery | `PRACTICED` + `EXPLAINED` (14/12/2026) | Ran the drift lab and the recovery runbook. Explains why a rule added outside Git is not removed (M1), why Argo CD does nothing on AWS drift, what sets RPO, and the three places to check after a restore. Gap: the app must re-read its configuration after the switch |
| P9 trial accounting and the statistics used | `PRACTICED` + `EXPLAINED` (14/12/2026) | Approved every window and decided every exclusion. Nearest-rank p95 always rounds up (met on re-ask, three new sizes correct); fixed sample size; `PENDING` billing; an H4 sentence that does not mislead |

## Learning gates (P2 to P9 closed)

| Phase | Closed | Evidence | Limit to remember |
|---|---|---|---|
| P3 | 14/11 | `docs/evidence/p3/DRF38_P3_ACCEPTANCE_AUDIT_20261106.md` §6 | Q3–Q5 to be re-asked orally at P11 |
| P4 | 22/11 | `docs/evidence/p4/P4-T4.2_TEACHBACK_20261121.md` | last two items rest on transfer cases |
| P5 | 25/11 | `docs/evidence/p5/P5-T4.3_TEACHBACK_20261125.md` | no predictions before the labs (owner's choice) |
| P6 | 28/11, owner decision | `docs/evidence/p6/P6-T4.3_TEACHBACK_20261128.md` | SQS, KEDA and checkpointing `EXPLAINED` only, no owner lab |
| P7, P8, P9 | 14/12 | `docs/evidence/p9/P9-T6_TEACHBACK_P7-P9_20261214.md` §4–§6 | answers given with hints first; two recheck answers repeat Claude's explanation |

P10: a committee-style teach-back after the upload (SPEC-P10 §7). Its eight questions also prepare the defense.

## Coaching rule

Use Coach or Pair mode for anything the owner must defend. Ask with context, an everyday example and a hint line.
Load older learning entries only to audit a claim or update this status from new evidence.
