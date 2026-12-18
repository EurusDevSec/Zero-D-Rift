---
name: zero-drift-resume
description: 'Use when a Zero D-Rift chat continues earlier work or was just compacted: /resume, continue, "tiếp tục", "đang tới đâu".'
---

# Zero D-Rift Resume

1. Read the active context unless it is already in context. Open the learning status
   only when the next action is about learning, and
   [context governance](../../references/context-governance.md) only when the packet is defective.
2. Query live Git HEAD/status, the last merges on `origin/main`, and run
   `../../scripts/check-context.sh` (bash). Treat mismatch or a stale warning as
   drift to investigate, not a reason to discard owner changes.
   Send these reads in one message.
3. Identify the active outcome and risk. Load the current task plus applicable
   acceptance/negative cases; read the full spec only for phase-wide or L3/L4 work.
4. Expand to linked ADRs/project documents only when a concrete decision needs them.
5. If the packet is stale, duplicated or cannot identify the next safe action,
   report the defect and repair the checkpoint before risky implementation.
6. Report verified, unverified, blocker, next action, evidence and authority/cost
   boundary; continue only within the user's request.

