# Claude entrypoint — Zero D-Rift

@AGENTS.md

`AGENTS.md` (shared rules for Claude and Codex) and the active context are imported here. They are already in context:
do not open them again unless they changed in this session or the chat was compacted. Still query live Git.

- Open `.agent/workflows/main-workflow.md` for build, review, ship or agent coordination, and
  `.agent/docs/LINEAR_DELIVERY.md` for Linear work. Not at every session start.
- Project skills are listed as `zero-drift-*`. Their real text is in `.agent/skills/`.
- Scope is `docs/de_cuong_tot_nghiep_ver3.md`. Linear owns live issue status and dates; the repository owns scope,
  contracts, code and evidence. If Linear is unavailable, mark its state unverified.
- When the owner approves a phase SPEC, run the phase gate checklist in `LINEAR_DELIVERY.md` in that same turn.
- One writer per file or resource. Preserve the owner's and other agents' uncommitted work; never reset it.
- Do not claim a review that did not happen. Never invent the owner's explanations or lab results.
- Planning or tracking approval does not authorize installs, Terraform runs, IAM, backend, quota or account changes,
  AWS apply, commit or push. An approval covers only what it names. No paid AWS resource runs between approved windows.

## Compact Instructions

Keep in the summary, in this order:

1. The owner's approvals, refusals and standing rules, word for word, with what each one covers.
2. Open work: a running AWS window first (RunId, expiry, teardown state), then processes and other sessions.
3. Exact paths, issue IDs, hashes and commands of the work in progress. Never account IDs, ARNs, IPs or endpoints.
4. What was verified and how, and what was not.
5. The one next step and who has to act.

Drop tool output, old drafts and anything already in Git, evidence files or the active context.

@.agent/workflows/active_context.md
