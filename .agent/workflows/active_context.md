---
project: Zero D-Rift
status: P10_IN_PROGRESS
active_phase: P10 (P2 to P9 closed; P9 closed 14/12)
active_task: P10-T3 advisor revision, report v3 to v4; then T4 slides, T5 video, T6 audit and review, T7 upload
active_feature: report book, slides, demo video and institute dossier (SPEC-P10)
active_spec: .agent/specs/SPEC-P10_REPORT_AND_DEFENSE_DOSSIER.md
current_learning: .agent/learning/CURRENT_STATUS.md
mode: Pair (Claude drafts, owner decides wording and reads every number)
authority: LOCAL_DOCUMENT_WORK_ONLY; no install, AWS, commit, push, send, sign or upload without the owner's word
last_reviewed: 2026-12-17
---

# Active Context

Current-state index, not scope, live AWS inventory or a transcript. This file is public on GitHub: no personal
data, identifiers or quotes from people. Claude's import drops the front matter, so the key facts are repeated here.

- **Status:** P10 in progress. **SPEC:** `.agent/specs/SPEC-P10_REPORT_AND_DEFENSE_DOSSIER.md` (approved 16/12, D1–D15).
- **Learning status:** `.agent/learning/CURRENT_STATUS.md` (P2–P9 gates closed; P10 teach-back comes after the upload).
- **Authority:** local document work only. Commit, push, PR, install, Linear writes outside the worked issue, hook or
  settings changes: the owner says so first. AWS: no window is open and none is approved; P10 cap 0 USD (D15).

## Current verified state (17/12)

- **Results are frozen:** tag `dataset-v1` (`a30d7ad`). H1–H6 all PASS. Figures and limits only from
  `docs/evidence/p9/P9_ACCEPTANCE_AUDIT_20261214.md` §3 and §6; cost 36.56 of 100 USD (`P9-T5_BILLS_20261214.md`).
- **Dates:** institute upload before 20/12 (aim 19/12), conference paper 24/12, defense 30/12, talk 10 minutes.
- **Report:** folder `docs/thesis/Thay_de_xuat_12_12_2026/`, ignored by Git and only in the main checkout (first line of
  `git worktree list`); a worktree does not show it. The Word file is the master: do not rebuild it from the old
  `c*.txt` sources, and do not use the 05/12 book in `HO_SO_NOP/`. Latest own version:
  `*_RaSoat_v3.docx` and `.pdf` (16/12 23:33, main body 65 pages). File names contain personal data: use globs.
- **Advisor's reply on v3:** `docs/thesis/*_v3_GVHD.docx` (17/12), 8 Word comments. The result numbers were confirmed;
  the remaining comments are mostly about form.
- **Linear (read 17/12):** DRF-111, 112, 113 In Review; DRF-114 to 117 Backlog.
- **Local branch `claude/p10-t2-claims`** (worktree `.claude/worktrees/blissful-curie-7985f3`, not pushed) holds
  `docs/evidence/p10/P10_CLAIM_REGISTER.md`, `experiments/analysis/check_report_numbers.py`, and SPEC-P10 corrections
  that win over the SPEC on `main`: D10 is a 10-minute talk with about 10 slides (not 15); the body is 60–70 pages; the
  report may show two redacted console screenshots (this last edit is uncommitted, owner agreed 16/12).
- **Main checkout** is behind `origin/main` and holds owner files: `docs/learning/zero-drift-explorer.*`,
  `docs/thesis/`, `experiments/runs/pilot-p8/`. Leave them; do tracked work in a worktree from `origin/main`.
- **Demo footage:** scenes 2, 3, 5 and 6 exist; scene 4 (batch) was never filmed (D8 covers it without AWS).

## Open decisions and blockers

1. **Owner asks the advisor:** may the opening part stay inside Chapter 1, or must it become its own "MỞ ĐẦU"?
2. **Page limit:** the advisor counts Chapter 1 to the end of the references, about 69 of 70 pages. Anything added
   means a cut elsewhere; never smaller type or margins.
3. **Owner supplies** the school's end pages (assignment decision, advisor's remarks, tracking sheet, grading sheet,
   committee minutes) and the signed BM03 and BM04.
4. **Scene 4 of the video:** evidence-based version without AWS (D8), or one short window with its own approval.
5. **D5:** second copy of the raw folders `~/zdr-p8-raw/P9-L3-*` (owner; evidence-loss risk).
6. The claim register branch needs a PR before P10-T6; the owner decides when.
7. **Cover wording:** "Báo cáo tốt nghiệp" or "Đồ án tốt nghiệp" (the advisor's v3 comment); the owner confirms before v4.

## Next safe action

On 17/12 the owner put agent optimization (branch `claude/agent-layer`) ahead of the report. When they return to the
report (upload target 19/12), start here:

1. Turn the 8 comments of `docs/thesis/*_v3_GVHD.docx` into a short change list: page, exact change, source rule. Show
   it to the owner and wait for a yes. Read only; close Word first if the file is locked.
2. After the yes: copy `*_RaSoat_v3.docx` to `*_RaSoat_v4.docx` in the same folder and edit only v4. v3 and the
   advisor's file stay byte-identical.
3. Check v4: word diff against v3 shows only listed changes; Chapter 1 to references at most 70 pages; no comment,
   highlight or tracked change left; no account ID, ARN, IP or endpoint; changed pages looked at as images.
4. Then P10-T4: about 10 slides for a 10-minute talk, every number from the claim register on the branch above.

## Owner working rules

Vietnamese, address the owner as "bạn", analogies, no text walls, no new abbreviations. Bash only. Every task leaves a
runbook with verify and undo. Explicit `git add` per file; PR and commit text in English; PR bodies without the
"Generated with" footer; the owner merges and runs `rm`. During an AWS window: no self-test questions. Never write
account IDs, ARNs, IPs, endpoints, node names or resource IDs into Git, Linear, evidence or chat. An agent never sends
to the advisor, signs or uploads.

## Context expansion

- Report content or wording: SPEC-P10 §1 (boundaries) and §4; numbers from the P9 audit, never from memory.
- Any AWS request: `.agent/memory/cold_memory.md` "Window operations" and `.agent/workflows/main-workflow.md`.
- Linear work or a phase gate: `.agent/docs/LINEAR_DELIVERY.md`. Past phases: `.agent/workflows/history_archive.md`, only when needed.

## Checkpoint rule

Follow [context governance](../references/context-governance.md): rewrite this index around the next safe action, move
finished items to one line in `.agent/workflows/history_archive.md`, update `last_reviewed`, run `.agent/scripts/check-context.sh`.
Live Git, Linear and AWS override this file.
