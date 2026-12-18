---
name: zero-drift-init
description: 'Use when starting Zero D-Rift for the first time in a chat or auditing the agent state: /init, start, "đầu ngày". Does not deploy anything.'
---

# Zero D-Rift Init

1. Read root `AGENTS.md`, active context and its referenced current learning status,
   unless already in context. For an audit of the agent state also read
   [context governance](../../references/context-governance.md).
2. Inspect live Git HEAD/status and repository structure before trusting any
   checkpoint. Run `../../scripts/check-context.sh` (bash).
3. Classify the request and repository as planning, implementation, experiment
   or release work, then load only the required canonical/spec/ADR sections.
4. Validate that active-context pointers exist and that the packet identifies one
   next safe action, evidence target and authority boundary.
5. If onboarding files are missing and the user asked to initialize, create only
   the minimum state documents required by the root constitution.
6. Report verified state, drift, active task, next action, blockers and evidence.

Do not create AWS resources, install controllers, commit or push as part of
initialization.
