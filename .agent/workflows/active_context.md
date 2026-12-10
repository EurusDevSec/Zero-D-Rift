---
project: Zero D-Rift
status: P8_IN_PROGRESS
active_phase: P8 (P7 technically accepted; P8 labs run on EKS 07/12)
active_task: P8-T4.3 freeze record waiting for owner approval and tag `campaign-v1`; then T5 audit, review, teach-back
active_feature: drift remediation, RDS recovery, campaign freeze (SPEC-P8)
active_spec: .agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md
current_learning: .agent/learning/CURRENT_STATUS.md
mode: Speed (Claude implements, owner approves)
authority: NO_INSTALL_NO_AWS_APPLY_UNTIL_TASK_GATES
last_reviewed: 2026-12-09
---

# Active Context

Current-state index, not scope, live AWS inventory or a transcript.
Follow [context governance](../references/context-governance.md). Chronology before 07/12:
`history_archive.md`. Durable lessons (window operations): `../memory/cold_memory.md`.

## Current verified state (07/12, `main` `67d25ba`)

- AWS holds only the retain allowlist (state bucket, `zero-drift-bootstrap`, MFA device). Window
  `P8-L3-20261207-01` destroyed 110, `inventory.sh` CLEAN 07:53Z. Delayed inventory and Bills: 08/12.
- P8 done on EKS 07/12 (PR #134): T0 PASS; T1 spike (M1 not corrected, M2 and M3 corrected);
  EXPERIMENT_PLAN 0.3.0 (a)–(b) approved: H4 = M3, `--poll` 60 s (ADR-0010 ACCEPTED); T2 C (5 dry M3,
  1 M1, negative denied); T3.2 (two recoveries PASS, negatives, failed path). Evidence `docs/evidence/p8/*20261207.md`.
- Cost incident 05–07/12: window `P8-L3-20261205-01` left running about 48 h (about 15–16 USD gross, a remainder
  estimate from Bills 10/12, credits). Owner booked it outside the P8 8 USD cap; recorded in `P8_L3_WINDOW_20261207.md`.
- P8 cap 8 USD: used about 1–2 (05/12 intended part) + 2.0–2.4 (07/12) gross; about 3.5–5 left.
- Linear: DRF-91, DRF-92, DRF-93, DRF-96 In Review; DRF-98 In Progress; DRF-99/100/101 Backlog.
- Open PRs: #133 draft (T4.1 harness, `hoang/drf-98-p8-t4-1-harness`); #132 draft (tenant-a batch on,
  needed for demo scene 4 in the pilot).
- Tools: Terraform 1.16.4, kubectl v1.35.10 (`/r/_Dev_tools/kubectl`), kind v0.33.0, Helm v4.2.2.
- School: product and report due 09/12, dossier to the institute before 20/12, defense 30/12.
  Report `docs/thesis/HO_SO_NOP/BAO_CAO_TOT_NGHIEP_20261205.docx` (BM07 cover) sent without Ch. 5–6.

## Open decisions and blockers

1. **T4.1 finding:** `observe.sh` polls about every 7–8 s (nominal 5 s) and missed one correction
   (`MUTATION_NOT_OBSERVED`, trial 05). Fix before any official H4 run.
2. **D14** (owner): R1 least privilege before the pilot, or record the deferral.
3. **Pilot window** (T4.2, owner approval and cap): D12 set H1×2, H2×2, H4×3 (M3), H5 pair, H6×1,
   suite×1; capture the provider `poll-interval` start line (VERSION_MATRIX `--poll` still
   `SOURCE_VERIFIED`); film demo scene 4 (needs PR #132); `export_metrics.sh includeIdle=true` (P7 scenario 2).
4. **Teach-back** (T5, one session after the phase): includes the skipped RPO prediction, the M1
   prediction miss, and every question deferred during the 07/12 window.
5. Paperwork: P7 audit §3 scenario 1 and §1 from `P8-T0_EKS_20261207.md`; Linear DRF-96 title says 04/12.
6. Teardown script lives only in the raw folder; promote it to `infra/p8-window/` with a runbook
   before the pilot (see cold memory "window operations").
7. Carried: ADR-0005 PROPOSED; teach-back Q3–Q5 of P3 at P11; endpoint check 7 (fix with R1).
8. T4.1 also needs an owner decision: may the trial runner push request commits to `main` (GitOps
   trigger for H1/H2)? Ask before finishing PR #133.
9. Demo video (advisor wants it fast): scenes 2, 3, 5, 6 filmed 07/12; scene 4 in the pilot; scenes 1
   and 7 need no AWS (owner films at home); then editing.
10. Thesis paperwork: **deferred until P9 is done** (owner, 07/12). Do not draft or suggest it before then.
   Later: send the report to the advisor; BM03 row 6; compare with the BM-05 template; Ch. 5 results.

## Next safe action

1. Owner reviews `docs/experiments/FREEZE_RECORD_campaign-v1.md` (run plan, pair mapping, P9 cap 17 USD) and
   approves with a timestamp; tag `campaign-v1` on the merge commit only on the owner's instruction.
2. 10/12: delayed inventory `down.sh 8 8` for windows 09/12 -01 and -02; owner reads Bills; ledger and
   freeze record §6 updated with the real figures.
3. T5: acceptance audit, review by a separate Claude session (freeze record included), owner teach-back.
4. After P8: update report Ch. 5 with preliminary P8 results; the paper is not raised before P8 is done.

## Owner working rules (also in Claude memory)

Vietnamese, address the owner as "bạn", analogies, no text walls; bash only; every task leaves a
runbook with verify and undo; no new labels (`P<n>-L3-<date>-<nn>`, `zdr-h4-…`, `zdr-h6-…`); no
self-test or prediction questions during an AWS window; never write account IDs, ARNs, IPs, endpoints,
node names or resource IDs into Git, Linear, evidence or chat; explicit `git add`; push and PR only
after the owner says so in that turn; PR bodies without the "Generated with" footer; owner merges.

## Context expansion

SPEC-P8 §5 and §9, EXPERIMENT_PLAN §15, ADR-0010, ADR-0011, runbooks `P8_SG_DRIFT.md`,
`P8_RDS_RECOVERY.md`, evidence `docs/evidence/p8/`. Live Git overrides this file.

## Checkpoint rule

Rewrite this index, update learning only from demonstration, run
check-context.sh and report actual Git/external state separately.
