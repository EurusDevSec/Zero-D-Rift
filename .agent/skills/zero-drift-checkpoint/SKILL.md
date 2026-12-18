---
name: zero-drift-checkpoint
description: 'Use when a Zero D-Rift session pauses or a task is finished: /save, checkpoint, "lưu lại", "cuối ngày", before /compact or before switching project.'
---

# Zero D-Rift Checkpoint

1. Read [context governance](../../references/context-governance.md), then capture
   changed files, live Git state, verification, failures, learning and cost/resources.
2. Classify new information into active state, ADR/canonical decision, evidence,
   learning, milestone history or disposable detail.
3. Rewrite `.agent/workflows/active_context.md` around the next safe action. Do
   not append chronology, duplicate canonical text or store Git HEAD as live truth.
   Update `last_reviewed`. The file is public: no personal data or identifiers.
4. Update `learning/CURRENT_STATUS.md` only from demonstrated evidence; append the
   full learning log, cold memory and history only when their specific criteria apply.
5. Run `../../scripts/check-context.sh`; show warnings, exact modified/untracked
   files and `git status --short` separately. Name the worktree and branch that hold
   the saved context: other chats see it only after it is merged and pulled.
6. Do not run `git add .`, commit or push. If explicitly requested, stage only the
   reviewed file list and report verification state.
7. Do not mark a feature/phase complete unless functional and learning DoD pass.

