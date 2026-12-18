# Zero D-Rift Learning Log

This file is the dated evidence history for demonstrated understanding and open
gaps. New sessions read `CURRENT_STATUS.md` first and load this full log only for
a learning update or audit. Generated artifacts alone do not award completion.

## Initial self-assessment — 2026-08-23

| Area | Starting evidence | Current level for project | Immediate action |
|---|---|---|---|
| AWS | CLF-C02, labs and small projects | Foundation/application | Deepen EKS, IAM/OIDC, cost and operational troubleshooting in P1–P2 |
| Kubernetes | Many labs and small projects | Foundation/application | Focus on reconciliation, CRDs, policy and failure diagnosis |
| Terraform | Used on AWS and DigitalOcean | Basic applied use | Strengthen state, module design, lifecycle and reproducible teardown |
| Crossplane | No hands-on use reported | New | Start with one managed S3 resource in P3 |
| kro | No hands-on use reported | New | Learn only after the Crossplane and CRD concepts are separated |
| KEDA/Karpenter | Not yet assessed | Unknown | Assess just before P6; do not front-load now |
| Experimental analysis | Not yet assessed | Unknown | Establish baseline and run-manifest schema in P1 |

## Entry template

```markdown
### YYYY-MM-DD — Topic
- Phase/task:
- Learning objective:
- Source(s) consulted:
- Prediction before lab:
- Micro-lab/change performed:
- Expected vs actual:
- Evidence path:
- Explain in my own words:
- Failure I can now diagnose:
- Remaining gap:
- Status: STARTED | PRACTICED | EXPLAINED | REPRODUCIBLE
```

Status meanings:

- `STARTED`: read or watched; no practical evidence.
- `PRACTICED`: completed a bounded exercise with evidence.
- `EXPLAINED`: can explain responsibility, flow and one failure mode.
- `REPRODUCIBLE`: can repeat the project-specific outcome from documentation.

### 2026-09-25 — System design and architectural boundaries

- Phase/task: P1 / Task 2
- Learning objective: Explain the bootstrap/platform boundary, controller
  responsibilities, shared-RDS decision and recovery isolation boundary.
- Source(s) consulted: `docs/de_cuong_tot_nghiep_ver3.md`,
  `docs/architecture/SYSTEM_DESIGN.md`, ADR-0003 and ADR-0004.
- Prediction before lab: Initially treated a resource object as the actor for a
  transition and did not distinguish Argo CD `Synced` from end-to-end `Ready`.
- Micro-lab/change performed: Traced the bounded `A -> B -> C -> D` request path
  on paper and reviewed failure scenarios for missing managed/external resources,
  dual ownership and database authorization. No controller or AWS resource was created.
- Expected vs actual: After guided correction, correctly located failures by the
  first missing object and the controller owning the preceding transition; also
  separated IRSA/IAM authorization from PostgreSQL privileges.
- Evidence path: `docs/architecture/SYSTEM_DESIGN.md`,
  `.agent/adr/ADR-0003_BOOTSTRAP_PLATFORM_BOUNDARY.md`, and
  `.agent/adr/ADR-0004_SHARED_RDS_AND_RECOVERY_DATABASE.md`.
- Explain in my own words: Terraform creates the EKS bootstrap foundation; Argo CD
  syncs Git state, kro expands a golden-path request, Kubernetes/Crossplane
  reconcile child resources, and readiness is distinct from sync. Shared RDS stays
  outside each sandbox request, while destructive recovery uses a separate PoC DB
  or clone.
- Failure I can now diagnose: Argo CD can be synced while a Crossplane resource is
  not ready; dual-managing one AWS resource can create a reconciliation loop; and
  successful secret retrieval does not grant PostgreSQL `CREATE SCHEMA` privilege.
- Remaining gap: Crossplane and kro have not been practiced hands-on. Exact
  versions, provider packages, Region, IAM scope, secret integration and
  management/deletion policies remain `UNVERIFIED` for later P1 tasks.
- Status: EXPLAINED

### 2026-09-25 — Version and compatibility baseline

- Phase/task: P1 / Task 3
- Learning objective: Distinguish a release pin, documented compatibility and
  project runtime evidence; explain why local Kubernetes evidence is not EKS evidence.
- Source(s) consulted: `docs/VERSION_MATRIX.md`, ADR-0005 and the official sources
  linked from the matrix.
- Prediction before lab: A release existing upstream might be mistaken for proof
  that an exact multi-component combination works in this project.
- Micro-lab/change performed: Agent completed the official-source compatibility
  spike and a read-only local tool probe. No cluster or controller was installed.
- Expected vs actual: The EKS 1.35 controller baseline was narrowed, while the
  Crossplane/provider/kro combination and OpenCost remain correctly `UNVERIFIED`.
  During teach-back the owner correctly separated release evidence, local kind
  compatibility evidence and EKS/AWS integration evidence.
- Evidence path: `docs/VERSION_MATRIX.md` and
  `.agent/adr/ADR-0005_KIND_LOCAL_FIRST_ENVIRONMENT.md`.
- Explain in my own words: Separate official releases do not prove that Crossplane
  core 2.4.0 and AWS provider 2.7.0 work together. A healthy provider on kind can
  prove Kubernetes/package compatibility, but real S3 creation still depends on
  EKS identity, IAM authorization, networking and AWS APIs. Kind was selected over
  k3d because it uses upstream Kubernetes 1.35, while K3s is a modified distribution.
- Failure I can now diagnose: Distinguish a package/controller compatibility
  failure from an IRSA/IAM/AWS external-resource failure, and avoid treating kind
  success as proof of EKS-specific behavior.
- Remaining gap: L2 kind and L3 EKS/AWS runtime evidence, exact artifact digests,
  ProviderRevision health and real external-resource tests do not yet exist.
- Status: EXPLAINED

### 2026-09-28 — Threat model and identity boundaries

- Phase/task: P1 / Task 4
- Learning objective: Explain the Git/CI, Kubernetes, IRSA/AWS, tenant and
  administrative trust boundaries and identify the evidence for a denied action.
- Source(s) consulted: `docs/security/THREAT_MODEL.md` and the official AWS EKS,
  Kubernetes, Kyverno and GitHub sources linked from it.
- Prediction before lab: Owner expected that a tenant-A Pod assuming tenant-A IAM
  role but reading tenant-B S3 data indicated an overly broad AWS authorization policy.
- Micro-lab/change performed: Reviewed IRSA flow, soft-tenancy boundary and T07/T08/T10,
  then diagnosed one cross-tenant S3 access scenario. No security control, cluster,
  IAM policy or AWS resource was created.
- Expected vs actual: Owner correctly separated a successful identity path from a
  failed authorization boundary and named STS caller identity, CloudTrail and policy
  review as evidence. Correction: the resource belongs to tenant B rather than a
  "Pod B", and the allow can originate from role identity/session policy or S3
  bucket/access-point policy rather than bucket policy alone.
- Evidence path: `docs/security/THREAT_MODEL.md`.
- Explain in my own words: If Pod A assumes Role A as intended, the identity flow
  works. If that role can read tenant-B S3 data, the authorization/isolation scope
  is too broad. Confirm the caller, inspect S3 data events and evaluate all relevant
  identity/resource policies to locate the allow path.
- Failure I can now diagnose: Distinguish wrong-role/trust failure from correct-role
  over-authorization and identify the evidence needed for cross-tenant S3 access.
- Remaining gap: Later L2/L3 positive and negative runtime tests, exact IAM policies,
  CloudTrail data-event configuration and VPC CNI/Kyverno enforcement.
- Status: EXPLAINED

### 2026-09-28 — Cost, quota and teardown guardrails

- Phase/task: P1 / Task 5
- Learning objective: Explain why scale-to-zero does not remove fixed AWS cost,
  compare public/NAT/endpoint egress options and identify the evidence required
  before paid AWS work.
- Source(s) consulted: `docs/de_cuong_tot_nghiep_ver3.md`,
  `docs/finops/COST_PLAN.md`, ADR-0006 and the dated AWS/Karpenter sources linked
  from the cost plan.
- Prediction before lab: Owner expected a second 100 USD guide reward to make
  200 USD credit available after completing the guide.
- Micro-lab/change performed: Agent completed the documentation-level cost plan
  and ran redacted read-only account, Billing and Price List probes. `us-east-1`,
  IAM-user STS access, EKS/EC2/VPC/RDS quota values, one enabled 100 USD credit
  and candidate On-Demand prices were observed; no resource or quota request was created.
- Expected vs actual: The 100 USD envelope, priced planning baseline,
  Budget/TTL/GPU guardrails and teardown contract are explicit. Region, one
  enabled 100 USD credit and selected applied quotas are account-verified; both
  G/VT On-Demand and Spot quotas are zero. The possible second credit remains
  correctly `UNVERIFIED_OWNER_PLANNED` until the guide is completed and re-queried.
- Evidence path: `docs/finops/COST_PLAN.md` and
  `.agent/adr/ADR-0006_POC_NETWORK_EGRESS_AND_COST_GUARDRAILS.md`.
- Explain in my own words: NAT Gateway retains its hourly charge and adds per-GB
  processing cost while it exists, so the short-lived PoC accepts public worker
  nodes instead. That trade-off requires no Internet ingress or SSH, restrictive
  security groups, IMDS controls, bounded EKS public API CIDR and private RDS.
  Additional credit does not expand the canonical 100 USD gross envelope.
  `Pod=0` removes workload Pods, not the EKS control plane, system nodes, RDS,
  public IPv4, EBS/snapshots, S3 objects, CloudWatch logs, load balancers or any
  accidentally retained NAT Gateway.
- Failure I can now diagnose: Distinguish workload scale-to-zero from infrastructure
  teardown, detect a fixed-cost resource that survived the run and identify a GPU
  launch blocked by zero G/VT vCPU quota.
- Remaining gap: Runtime billing lag, Spot price/capacity and the separately
  approved GPU quota-increase decision remain future campaign evidence.
- Status: EXPLAINED

### 2026-09-29 — Baseline and experiment contract

- Phase/task: P1 / Task 6
- Learning objective: Explain why event boundaries, timeout, failure, exclusion
  and dataset-freeze rules must be registered before official trials.
- Source(s) consulted: `docs/de_cuong_tot_nghiep_ver3.md`,
  `docs/experiments/EXPERIMENT_PLAN.md`, the threat-model evidence rules and the
  project Definition of Done.
- Prediction before lab: Owner needed to distinguish a real system failure after
  `t0` from an invalid measurement that may be excluded.
- Micro-lab/change performed: Created the documentation-level experiment contract
  and parsed one manifest marked `SYNTHETIC`, `official=false` and `EXCLUDED`.
  No cluster, AWS resource or observed trial was created.
- Expected vs actual: H1–H6 targets/sample counts, manual baselines, event/timeout
  rules, retained failures, pre-registered exclusions, JSONL/CSV shapes and
  dataset freeze are explicit. Synthetic exclusion guards and JSON parsing pass.
- Evidence path: `docs/experiments/EXPERIMENT_PLAN.md` and
  `docs/experiments/examples/SYNTHETIC_RUN_MANIFEST.json`.
- Explain in my own words: After `t0`, a timeout or system failure is a real trial
  outcome, so it remains in the denominator and counts as failure. Exclusion is
  only for an invalid measurement, such as missing collector evidence or use of
  the wrong frozen artifact. Freezing timeout, success and exclusion rules before
  results prevents cherry-picking bad outcomes and keeps the thesis conclusion
  comparable and defensible.
- Failure I can now diagnose: A post-`t0` capacity or timeout outcome is a retained
  failed trial, whereas a registered measurement-pipeline failure can be excluded
  with its reason code and evidence.
- Remaining gap: Later harness implementation, campaign freeze and real L3/L4
  trial evidence; these are not prerequisites for the P1 learning gate.
- Status: EXPLAINED

### 2026-09-29 — P1 retention and P2-readiness audit

- Phase/task: P1 / Task 7
- Learning objective: Reconstruct the P1 system boundary and diagnose a small
  number of cross-layer scenarios without reading generated prose verbatim.
- Source(s) consulted: P1 spec, ver3, system design, version matrix, threat model,
  cost plan, experiment contract and ADR-0003 through ADR-0006.
- Prediction before lab: Prior guided answers might show point-in-time recognition
  without durable independent recall or hands-on understanding.
- Micro-lab/change performed: Documentation/path consistency audit plus bounded
  paper scenarios for Argo/Crossplane readiness, AWS authorization, bootstrap
  dependency, IRSA and soft tenant isolation. No local cluster, controller, IAM
  policy or AWS resource was created.
- Expected vs actual: Required P1 artifacts are aligned after correcting stale
  status references. The owner initially self-assessed only high-level recognition,
  then independently located controller/AWS failure boundaries, traced IRSA and
  bounded soft-tenancy claims. This supports current `EXPLAINED`, not hands-on or
  durable `PRACTICED`/`REPRODUCIBLE` mastery.
- Evidence path: `.agent/specs/SPEC-P1_FOUNDATION_AND_COMPATIBILITY.md` and the
  canonical P1 documents listed there.
- Explain in my own words: Argo can be synced while a Crossplane managed resource
  and AWS resource are not ready. Provider health proves the controller runtime,
  not IAM authorization. Terraform creates the first EKS because Crossplane needs
  an existing Kubernetes runtime. IRSA exchanges a ServiceAccount token through
  OIDC/trust and STS before service permission is evaluated. Namespace controls
  reduce tenant access but shared EKS/VPC and privileged components keep isolation soft.
- Failure I can now diagnose: Distinguish Argo sync from end-to-end readiness;
  controller health from AWS authorization; STS trust failure from S3 permission
  failure; and a passed RBAC negative test from a hard-isolation claim.
- Remaining gap: No hands-on Terraform state cycle, controller runtime, real IRSA,
  NetworkPolicy/RBAC suite or AWS reconciliation evidence exists. These gaps move
  to the bounded P2-P5 micro-labs and must not be described as mastered.
- Status: EXPLAINED

### 2026-11-05 — P2 Terraform lab, L3 window and teach-back (DRF-13 AC-02)

- Phase/task: P2 / Task 9
- Learning objective: Predict and explain the project Terraform state, dependency,
  plan-change and teardown flow (SPEC-P2 §3, §7).
- Source(s) consulted: SPEC-P2, ADR-0006, ADR-0007, COST_PLAN §11, P2 runbooks.
- Prediction before lab: Owner predicted 9 adds with VPC first, parallel subnets and
  endpoint, cluster group last, NOOP on re-plan, update (not replace) for a version
  change, and replacement of EKS/OIDC/node on a cluster rename.
- Micro-lab/change performed: Local `terraform_data` lab
  `playground/runs/TF-T01-20261030-01` on 05/11 (plan 9, apply, NOOP, version change,
  rename, destroy to state 0). Earlier: L3 window P2-L3-20261104-01 on AWS (apply 51,
  smoke 33/33, admin removal, destroy 50) with owner approval, MFA and merges.
- Expected vs actual: All predictions matched (version change 0/2/0; rename 3/6/3).
  The reason for VPC-first was corrected from "first in the file" to "referenced by
  others". `-/+` (replace) was new.
- Evidence path: `docs/evidence/p2/DRF13_P2_ACCEPTANCE_AUDIT_20261104.md`,
  `docs/evidence/p2/DRF11_L3_RUN_20261104.md`.
- Explain in my own words: State maps code to real IDs; a leak exposes account ID,
  ARNs, endpoint and the system map. NAT is removed for cost (≈ 0.045 USD/h plus
  per-GB, against a 100 USD cap); compensated by public-subnet nodes through a free
  IGW, no inbound/SSH, IMDSv2 hop 1, S3 gateway endpoint, private DB subnets; a PoC,
  not production, trade-off. Terraform errors appear before AWS calls (reference,
  variable validation, lock); authorization errors read AccessDenied/not authorized;
  a node that cannot join shows empty/NotReady nodes or a failed node group health.
  NOOP proves code matches state, not that resources work or that nothing exists
  outside state; teardown needs state 0, inventory CLEAN, a delayed inventory and
  next-day billing.
- Failure I can now diagnose: Localize a bootstrap failure to Terraform, AWS IAM or
  EKS node join; recognize resources created outside state.
- Remaining gap: Losing state (Terraform would try to recreate and orphan real
  resources) and plaintext secrets in state were not mentioned. The S3 gateway
  endpoint only carries ECR image layers; ECR API calls still use the Internet path
  because there are no interface endpoints.
- Status: PRACTICED + EXPLAINED (project Terraform/state/dependency/teardown)

### 2026-11-14 — P3 controller lab on kind and partial teach-back (DRF-38)

- Phase/task: P3 / Task 6
- Learning objective: Trace Git → Argo CD → kro → Crossplane → AWS and the delete
  semantics by hand (SPEC-P3 §7).
- Source(s) consulted: `docs/runbooks/P3_TEACHBACK_LAB.md`, DRF37 window evidence.
- Prediction before lab: none recorded (hands-on mode).
- Micro-lab/change performed: Owner ran lab parts 0–7 on kind `zdr-p3-lab`
  (v1.35.8, Argo CD v3.5.7), typing every command and pasting output; Claude guided.
- Expected vs actual: Parts 0–4 matched. A pasted `\` continuation silently created a
  v1.37.0 cluster; owner recreated it. Part 5 differed: removing the provider app
  deleted the Bucket CRD and the MR (no stuck MR); the kro instance and the
  ClusterProviderConfig (`in-use`, `users=1`) stuck instead.
- Evidence path: `docs/evidence/p3/DRF38_P3_ACCEPTANCE_AUDIT_20261106.md` §6.
- Explain in my own words: Q1 and Q2 recorded verbatim in the audit. Argo green means
  the cluster matches Git, nothing about AWS; debug order apps → instance → MR →
  describe → provider log.
- Failure I can now diagnose: Argo Synced/Healthy while the instance waits on a
  dependency (observed, explanation partial).
- Remaining gap (first answers): kro (not Crossplane) renders the RGD into the MR;
  the Argo tracking annotation is the Argo→instance evidence; instance was
  IN_PROGRESS and MR SYNCED False; Q3–Q6 not answered.
- Second answers (same day): owner corrected Q1–Q2 and answered Q3–Q6 (verbatim in
  audit §6.2). All match the lab output. Q3–Q6 came as a pasted block close to
  Claude's wording, so authorship is not verified (audit §6.5); re-ask Q3–Q5 at P11.
- Status: PRACTICED + EXPLAINED (Argo CD, kro, Crossplane), provenance limit noted

### 2026-11-17 — P4 pins, digests and TLS mode (DRF-40 part B)

- Phase/task: P4 / P4-T1 part B
- Learning objective: Explain why the RDS engine and images are pinned, and what
  `rds.force_ssl` does and does not enforce.
- Source(s) consulted: `docs/runbooks/P4_PINS_AND_PRICES.md`, evidence
  `docs/evidence/p4/P4-T1_PINS_PRICES_20261117.md`, Claude's explanation in chat.
- Prediction before lab: none recorded; the runbook stated expected values.
- Micro-lab/change performed: Owner typed the read-only AWS CLI in an MFA session
  and pasted the output. Skipping `export V` once left the orderable query unfiltered;
  owner set it and reran.
- Expected vs actual: All values matched (17.11 offered, default 17.9; t4g.micro gp3;
  `force_ssl=1`; prices unchanged).
- Explain in my own words (owner, 17/11): Q1: pin 17.11, because the default can change
  and silently create drift. Q2: a tag can move, a digest is bound to the image
  content. Q3 first answer: `force_ssl=1` makes the app use TLS *and* verify the CA.
  That answer mixed up two things. Claude corrected it: RDS enforces encryption, the
  app chooses verification. Follow-up question: "require vẫn kết nối được nhưng không
  đạt yêu cầu bảo mật của p4 bởi vì nó chỉ có mã hoá nhưng không kiểm CA … nếu ai làm
  giả server vẫn lừa được app cho nên phải dùng verify-full".
- Failure I can now diagnose: An app that connects with `sslmode=require` works but
  is open to a fake server; an app with no TLS is refused by RDS.
- Remaining gap: Q1–Q2 and part of the follow-up mirror Claude's wording, so they
  show recall more than independent explanation. The follow-up applies the idea to a
  new case correctly. `auto_minor_version_upgrade` (a second drift source) was
  introduced by Claude and has not been explained back.
- Status: EXPLAINED (version/digest pinning, TLS encryption vs CA verification),
  provenance limit noted; PRACTICED only for read-only CLI, not for a TLS connection

### 2026-11-22 — P4 RAGSandbox: graph, IRSA, secrets and PostgreSQL credentials (DRF-51, DRF-56, DRF-57)

- Phase/task: P4 / P4-T3.2 (kind graph lab), P4-T4.1 (L3 window 21/11), P4-T4.2 (teach-back, confirm window 22/11)
- Learning objective: SPEC-P4 §7/§8: explain IRSA for the workload, the secret flow, and the
  three PostgreSQL credential tiers. Also close the open graph and retry questions from DRF-51
  and the `db-init` idempotency question from DRF-45.
- Source(s) consulted: runbook `docs/runbooks/P4_RAG_SANDBOX.md`, the L2 and L3 evidence, Claude's explanations in chat.
- Prediction before lab: kind lab G1–G11 predictions recorded in
  `docs/evidence/p4/P4-T3.2_L2_KIND_GRAPH_20261119.md` (most matched; G5 and G11 partly wrong); micro-lab prediction 21/11.
- Micro-lab/change performed: owner ran the kind graph lab and both EKS micro-labs (21/11 and 22/11).
  On 22/11 the owner kept the line `sts get-caller-identity` → `assumed-role/zero-drift-rag-tenant-a/…`, `OWN_OK`, `OTHER_DENIED`.
- Expected vs actual: own bucket readable, other tenant `AccessDenied`, as predicted.
- Evidence path: `docs/evidence/p4/P4-T4.2_TEACHBACK_20261121.md`, audit §1.
- Explain in my own words (22/11, typed, no hints): see the teach-back file.
  - The four DRF-51/45 questions:
    - the bucket waits for bootstrap because of a graph reference, and no AWS resource is created before the request is checked;
    - retry goes through Git, because a hand delete re-creates the same Job;
    - the orphan Pod is cleaned by label or by teardown;
    - `db-init` must not rotate the key, because two stores would drift.
  - Two transfer cases not in the docs. The owner derived both:
    - a leaked sandbox password: scope, network path, rotation via a new secret plus `bootstrapAttempt`;
    - a Kubernetes Secret committed to GitOps: CI rules, who can read it, rotate first.
- Failure I can now diagnose: Synced + Running but not Ready (instance → Job → children).
  Also `42501` versus an IAM denial, and why a deleted request leaves schema, role and secret behind.
- Remaining gap:
  - details the owner missed:
    - RDS ingress is the node security group, not the whole VPC;
    - Secrets Manager needs a force delete to recreate the same name;
    - `ALTER ROLE` keeps sessions that are already open;
    - without branch protection, a red CI does not block a merge;
  - the `propagationPolicy` cause of the orphan Pod is still a hypothesis;
  - Q3 and 6c of 21/11 were summaries close to prior wording, now superseded by the transfer cases.
- Status: PRACTICED + EXPLAINED (IRSA workload, secret flow, PostgreSQL credential tiers, kro graph and retry)

### 2026-11-24 — P5 guardrails on kind: baseline and Kyverno labs (DRF-66, DRF-67)
- Phase/task: P5-T2.1 B and P5-T2.2 B.
- Learning objective: see which layer refuses each unsafe or oversized Pod, and how Kyverno behaves on outage and uninstall.
- Source(s) consulted: `docs/runbooks/P5_L2_KIND_BASELINE.md`, `docs/runbooks/P5_L2_KIND_KYVERNO.md`; Claude explained P5 with the apartment-building analogy first.
- Prediction before lab: none. The owner chose to run without predicting ("chắc chắn tôi không đoán được đâu chỉ có làm thôi").
- Micro-lab/change performed: the owner ran both runbooks end to end in Git Bash and pasted every output; Claude read each one with them.
- Expected vs actual: every step matched the runbooks. That includes the step 0b add-on (a Pod with its own token gets 403), fail open on a graceful scale to zero, fail closed when the Service is unreachable, and no webhook left after the ordered uninstall.
- Evidence path: `docs/evidence/p5/P5-T2.1_L2_KIND_BASELINE_20261124.md`, `docs/evidence/p5/P5-T2.2_L2_KIND_KYVERNO_20261124.md`.
- Explain in my own words (typed, no hints):
  - "big bị chặn vì vượt giới hạn từng container";
  - "noreq qua vì LimitRange điền resources trước Kyverno".
- Failure I can now diagnose: not yet shown in the owner's own words.
- Remaining gap:
  - quota (namespace total) versus LimitRange (per container);
  - when `zdr-require-resources` matters;
  - fail open versus fail closed;
  - NetworkPolicy and IRSA (EKS only);
  - SPEC-P5 §7 teach-back not started.
- Status: PRACTICED

### 2026-11-25 — P5 EKS micro-lab and SPEC-P5 §7 teach-back (DRF-71, DRF-72)
- Phase/task: P5-T4.2 D3 and P5-T4.3.
- Learning objective: explain each P5 guardrail layer, its limits and its failure modes in own words.
- Source(s) consulted: SPEC-P5 §7; the L3 window evidence; Claude asked one question at a time with a hint line, and gave feedback and an analogy after each answer.
- Prediction before lab: none (owner's choice for the window).
- Micro-lab/change performed: the owner typed one forbidden request per layer on EKS (RBAC, Pod Security, quota, Kyverno, AppProject, NetworkPolicy); every output matched.
- Expected vs actual: teach-back Q1–Q7 and a quota question all met; two small corrections (Q2 tenant-a egress, Q3 VPC range in the 443 `except`).
- Evidence path: `docs/evidence/p5/P5-T4.3_TEACHBACK_20261125.md`, `docs/evidence/p5/P5-T4.2_L3_WINDOW_20261125.md` §7.
- Explain in my own words (typed; quoted verbatim in the evidence file):
  - "mạng chỉ quyết no có đi tới được hay không , iam quyết định được làm gì sau khi đã tới nơi";
  - "tenant chỉ cần tạo một pod cdùng service accoutn name đó là mượn được quyền platform";
  - "limit range nhìn vào từng container hoặc pod còn resource quota là tổng cả namespace".
- Failure I can now diagnose: tenant-a still reaches tenant-b (PolicyEndpoint missing versus a wrong policy); Kyverno outage (scale to zero opens admission, unreachable closes it for tenants only).
- Remaining gap: when `zdr-require-resources` matters (LimitRange fills defaults first); no prediction-based evidence for P5.
- Status: PRACTICED + EXPLAINED

### 2026-11-28 — SPEC-P6 §7 teach-back (DRF-81)
- Phase/task: P6-T4.3.
- Learning objective: explain the P6 chain, failure handling, cost guards and teardown order in own words.
- Source(s) consulted: SPEC-P6 §7; P6 evidence; Claude asked one question at a time with a restaurant analogy, gave hints and corrections, and recorded each answer verbatim.
- Prediction before lab: none.
- Micro-lab/change performed: none in this session (EKS micro-lab M1, M2, M4 typed on 26/11).
- Expected vs actual: warm-up met; Q1–Q5, Q7, Q8 met after hints; Q6 (fixed cost at zero Pods) not met first, met on re-ask in the same session.
- Evidence path: `docs/evidence/p6/P6-T4.3_TEACHBACK_20261128.md`.
- Explain in my own words (typed; quoted verbatim in the evidence file):
  - "muốn xem phiếu thì phải có được aws cho phép nhìn hộp cho nên phỉa kiểm tra Keda có quyền nhìn đo skhông";
  - "có một cái chặn điều này đó chính là cái messege bị nhận hỏng 3 lần thì nó bị chuyển sang DLQ";
  - "sai vì vẫn còn chi phí cố định chạy".
- Failure I can now diagnose: message stuck in the queue (walk SQS → KEDA IAM → Job → Pending → NodeClaim → node Ready); launch failure versus Spot reclaim; orphaned nodes when Karpenter is removed first.
- Remaining gap: no owner lab for SQS, KEDA or checkpointing; misconceptions corrected in session (checkpoint location, system node capacity type, H5 versus run length, teardown order); re-ask 2a, 3b, 4, 7, 8.
- Status: Karpenter PRACTICED + EXPLAINED; SQS, KEDA, checkpointing EXPLAINED. Gate closed by owner decision with these gaps.

### 2026-12-14 — Combined P7–P9 teach-back (DRF-110) and P7-T1 micro-lab (DRF-82)
- Phase/task: P9-T6, covering SPEC-P9 §7, SPEC-P8 §7 and SPEC-P7 §7.
- Source(s) consulted: the three SPECs; Claude gave context, an everyday example and a hint per question, then a six-question recheck without hints.
- Expected vs actual: first pass 12 met, 7 met on re-ask, 3 partial, one part not answered; recheck 6/6.
- Evidence path: `docs/evidence/p9/P9-T6_TEACHBACK_P7-P9_20261214.md` (verbatim answers), `docs/evidence/p7/P7-T1_MICROLAB_SHEET.md`.
- Remaining gap: two recheck answers repeat explanations Claude had given; see the limits in `CURRENT_STATUS.md`.
- Status: PRACTICED + EXPLAINED for every P7, P8 and P9 area.
