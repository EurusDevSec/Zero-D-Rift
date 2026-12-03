---
project: Zero D-Rift
status: P7_SPEC_APPROVED
active_phase: P7 (P6 closed 28/11)
active_task: P7-T5.1 window P7-L3-20261202-01 closed, inventory CLEAN; Bills and delayed inventory 03/12 (DRF-89)
active_feature: cost and utilization instrumentation, manual baselines (SPEC-P7)
active_spec: .agent/specs/SPEC-P7_COST_OBSERVABILITY_AND_BASELINE.md
current_learning: .agent/learning/CURRENT_STATUS.md
mode: Coach
authority: NO_INSTALL_NO_AWS_APPLY_UNTIL_TASK_GATES
last_reviewed: 2026-12-02
---

# Active Context

Current-state index, not scope, live AWS inventory or a transcript.
Follow [context governance](../references/context-governance.md).

## Current verified state

- P2 accepted 05/11 (`docs/evidence/p2/`). P3 done 14/11 (PR #31, audit
  `docs/evidence/p3/DRF38_P3_ACCEPTANCE_AUDIT_20261106.md`).
- AWS holds only the retain allowlist: Terraform state bucket, role
  `zero-drift-bootstrap`, MFA device. No cluster.
- R1 least privilege still deferred (no `zero-drift-p3-*` role, no `PutRolePolicy`).
- Tools: Terraform 1.16.4, kubectl v1.35.10, kind v0.33.0 (always pass `--image`), Helm v4.2.2.
- ADR-0008 `ACCEPTED` 14/11; ADR-0009 `ACCEPTED` 17/11 (P6 on CPU nodes).
- **P4 technically done** (audit `docs/evidence/p4/P4_ACCEPTANCE_AUDIT_20261121.md`):
  windows `P4-L3-20261121-01` and `P4-L3-20261122-01`, 65 destroyed, inventory
  CLEAN; Codex APPROVE at `70ad8d8` (audit 5.4); `fec7847` (Copilot follow-up)
  not Codex-checked. Teach-back: all SPEC-P4 §8 targets met, including transfer
  cases A and B (`P4-T4.2_TEACHBACK_20261121.md`, PR #60).
- **SPEC-P5** `OWNER_APPROVED_20261122` (PR #61, #62); Codex APPROVE at `26d3481`.
- [Linear routing](../docs/LINEAR_DELIVERY.md): P4 = 10 issues, DRF-40,
  DRF-44 → 45/46, DRF-49 → 50/51, DRF-55 → 56/57. P5 = 9 issues created 22/11:
  DRF-64 (T1), DRF-65 → 66/67, DRF-68 (T3), DRF-69 → 70/71/72, due 23/11;
  DRF-18 cancelled as superseded.

## Drafts and local records (read before writing anything new)

- **Fable 5.2 SPEC drafts P6–P9** (16/11, owner request) on branch
  `claude/specs-p5-p9-draft-ecc762`, not merged. At each phase gate start from
  that draft and recheck it against `main`; never write a new SPEC from
  scratch. SPEC-P6 predates ADR-0009 and must follow it. Index:
  `docs/README.md` §3.
- **Owner side-chat records** (21/11, committed in PR #63):
  `.agent/references/AI_INFRA_COST.md` (cost-motivation sources with a
  reliability column), `docs/learning/` (visual explorer), and the repo-map
  rewrite of `docs/README.md`. They record real owner discussions, not agent
  invention. Do not delete or overwrite them; cite a claim only at the
  reliability its own row states.

## Open decisions and blockers

1. Rebaseline done 25/11 (SPEC-P6 D13, ROADMAP); the internal 02/12 target
   moved to 14/12 and the school dates are still UNCONFIRMED; ver3 §12.1 forbids
   cutting trials, acceptance, learning gate or teardown. D12 (branch
   protection) deferred by the owner, so T01 stays an open limit.
2. P4 closed: billing (Bills gross 0.73 USD, audit §6.1), delayed inventory
   CLEAN 24/11 06:20Z (audit §6.2), Linear P4 issues Done 24/11. RDS 0.12 and
   Glue to inspect, not gating.
6. Kyverno findings F1–F6 (SPEC-P5 §10): a graceful scale-down removes the
   webhooks (admission open); only "unreachable" fails closed. Decided 25/11
   (owner delegated to Claude): §4 split into two scenarios, both met on EKS.
3. Carried from P3 (not gates): re-ask teach-back Q3–Q5 at P11; endpoint check 7
   only type-checks `aws:ResourceAccount` (fix with R1).
4. ADR-0005 still PROPOSED (owner review).
5. SPEC approval is not AWS approval: every window needs its own execution
   approval, cost check, stop time and teardown owner.

## Next safe action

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

## Context expansion

Use SPEC-P6, ADR-0009, THREAT_MODEL §6.4 and §11, ver3 §6.5, §9.2 and §12,
ADR-0003/0006/0008, P5 audit §3.1 and §4, LEARNING_ROADMAP row P6. Live Git overrides this file.

## Checkpoint rule

Rewrite this index, update learning only from demonstration, run
check-context.sh and report actual Git/external state separately.
