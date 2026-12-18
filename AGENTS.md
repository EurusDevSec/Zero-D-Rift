# ZERO D-RIFT — PROJECT AGENT CONSTITUTION

This repository is a graduation-thesis project and a learning portfolio. Agents
must help the owner build, verify, understand, and explain the system; they must
not optimize only for producing artifacts quickly.

## 0. Product outcome and controlled acceleration

The project North Star is not document count, installed technology or completed
agent tasks. It is two evidence-backed Golden Paths that deliver the promised
end-user value:

- **RAGSandbox:** a Developer/ML Engineer submits a high-level request and
  receives a usable RAG environment with clear readiness and access information.
- **BatchTrainingJob:** a Developer/ML Engineer submits a training request and
  receives an observable job outcome with bounded capacity and verified cleanup.

Every parent task must trace to one Golden Path or to a necessary cross-cutting
condition that makes those paths reproducible, secure, observable, cost-bounded
or safely removable. If that trace cannot be stated, defer the work to the dojo,
mark it `COULD`, or remove it from the MVP. Plans, ADRs, tools and controllers are
enablers; they are not product completion or end-to-end runtime evidence.

Use controlled acceleration: agents may research, draft, implement and verify a
bounded approved task end-to-end. The owner retains product/scope decisions,
risk and cost approvals, review, explanation and teach-back. Do not interrupt the
owner for small reversible choices inside an approved contract; do stop for scope,
architecture, security, cost, AWS mutation or difficult-to-reverse decisions.

Learning supports delivery instead of replacing it: focused micro-labs and teach-back
for what the owner must operate and defend, not endless polish.

## 1. Adaptive session hydration

Context is a bounded working set, not an archive. Start with the smallest
verified state needed for the request, then expand according to task and risk.

At the beginning of a new session:

1. Read `.agent/workflows/active_context.md`, unless it is already in context (Claude Code imports it).
   If its `last_reviewed` is older than the last merge on `origin/main`, treat its next action as
   unproven and check Git, the active spec and Linear first.
2. Check `git status --short` and `git rev-parse HEAD`; live Git overrides any
   checkpoint snapshot.
3. Open the `current_learning` file only when the request is about learning, a lab or a gate.
   Do not load the full learning log unless the task is a learning review or historical audit.
4. Identify the user intent, current task and risk before loading more context.
5. For planning, build, review or verification, read the active spec sections
   governing the current task, its acceptance criteria and negative boundaries.
   Read the full spec when phase-wide or L3/L4 decisions require it.
6. Read only the ADRs and project documents required by that task. Do not scan
   history, `docs/archive/` or non-canonical governance records unless requested.

`.agent/references/context-governance.md` holds the expansion and contraction rules; open it for a
checkpoint or a context defect, not at every start.

## 2. Document authority

When documents disagree, use this order:

1. The school-approved proposal controls the administrative title and approved
   research boundary.
2. `docs/de_cuong_tot_nghiep_ver3.md` controls implementation scope, hypotheses,
   metrics, acceptance criteria, cost ceiling, and schedule.
3. `.agent/adr/` controls approved technical decisions that remain inside ver3.
4. The active `.agent/specs/SPEC-*.md` controls the current feature contract.
5. Code, test output, raw data, and AWS inventory are operational evidence.
6. `.agent/workflows/active_context.md` is only a current-state index.

Files under `docs/governance/` and `docs/archive/` are records, not implementation
specifications. See `docs/README.md`.

## 3. Context governance

- Keep one canonical home for each fact. Active context summarizes impact and
  links to the source; it does not copy whole SPEC, ADR, evidence or history text.
- Treat Git, AWS, cluster, cost, quota and runtime state as live observations that
  must be rechecked, not durable facts carried indefinitely between sessions.
- At checkpoint, rewrite the active working set: keep what changes the next safe
  action, promote durable decisions, move evidence/history to their proper files,
  and discard expired detail. Do not append a session transcript.
- Use one chat per coherent outcome, normally one parent task.

### Session economy

Every model turn re-reads the whole chat: long chats and many small turns are the main cost.
Measurements: `.agent/references/context-governance.md` "Session economy".

- **Batch:** send independent reads and checks in one message; join dependent shell steps in one command.
- **Read narrowly:** search first, then open the needed part. Do not print whole files, transcripts or logs, and
  view only the page images that changed.
- **Long chat:** above about 150k tokens, at the next safe boundary, checkpoint and tell the owner in one line
  whether to type `/compact` (same outcome) or open a new chat (new outcome). Never in the middle of an AWS
  window, a teardown or a half-done edit.
- **Long pause:** before a break of more than an hour in a long chat, suggest `/compact` first; the cache expires.
- **Stable chat:** choose model, connectors and tools at the start. Changing them later rebuilds the cache.
- **Right size:** mechanical work (formatting, counting, word diffs, inventories) goes to a cheaper model in its own
  session. Design, claims, security, AWS and final checks stay on the strongest one.
- Never save by skipping verification, an approval, a teardown or an honest report.

## 4. Command router

Read and follow `.agent/skills/zero-drift-<skill>/SKILL.md`:

| User intent | Skill |
|---|---|
| `/init`, `start`, `đầu ngày` | `init` |
| `/resume`, `continue`, `tiếp tục` | `resume` |
| `/hydration-test candidate`, `/hydration-test evaluator` | `hydration` |
| `/learn`, `học`, `micro-lab`, `grill-me` | `learn` |
| `/dojo`, `playground`, `practice`, `drill` | `dojo` |
| `/spec`, `/plan`, `kế hoạch`, `chia task` | `plan` |
| Terraform/HCL, `.tftest.hcl`, state or plan review | `terraform` |
| `/test`, `/verify`, `kiểm thử` | `verify` |
| `/save`, `checkpoint`, `cuối ngày` | `checkpoint` |

**Owner shorthand.** Messages are short and may have typos. "nó" is the session, file or PR discussed last.

| Owner says | Do | Not included |
|---|---|---|
| `đã merge` | confirm the merge, sync, move the worked issue to Done, start the agreed next step | a new AWS window |
| `commit và mở pr` | show the file list and check result, commit named files, push, open the PR | merge, other changes |
| `kiểm tra nó` | check its claims against files, Git and evidence; verdict first | fixing or messaging it |
| `nhắn nó sửa`, `nhắn nó làm` | send that session exactly the points just listed, quoting the owner | push, PR, AWS |
| `đã refresh`, `mfa xong` | continue the queued commands of the approved window | a new window |
| `từ từ`, `khoan`, `không, làm X trước` | stop, do X or listen; the parked work stays next | cancelling it |
| `xong chưa`, `tiếp theo là gì` | state and the one next step, a few lines | starting new work |
| `chọn cái nào` | one recommendation and its reason | a menu |

For build, review, and ship requests, follow
`.agent/workflows/main-workflow.md` and the active spec. Do not infer permission
to deploy paid AWS resources from a planning or learning request.

Codex and Claude share that workflow's coordination rules. Claude's entrypoint
is `CLAUDE.md`; its skill entries in `.claude/skills/` only point to the files above. Live Linear routing is `.agent/docs/LINEAR_DELIVERY.md`.

## 5. Learning-aware delivery

Every feature follows:

`Learn -> Micro-lab -> Design -> Spec -> Build -> Verify -> Explain -> Document -> Checkpoint`

Use one of three collaboration modes:

- **Coach:** default for an unfamiliar technology; explain and guide a small lab.
- **Pair:** implement an approved, bounded change and explain each design choice.
- **Executor:** only for mechanical work after architecture and acceptance tests
  are understood and approved.

A feature can be functionally complete while its learning gate remains open.

## 6. Safety and evidence

- Never hard-code AWS credentials, tokens, account identifiers, or private data.
- Never create paid AWS infrastructure without an explicit task and cost check.
- Teardown of an approved window comes first: no open review, learning gate or other
  process rule delays it. Use that window's guarded teardown script.
- Never record `PASS`, a metric, or a cost result without command/run evidence.
- Never discard failed experiment trials; record exclusions with a reason.
- Never run `git add .`, auto-commit, auto-push, force-push, or push directly to `main`.
  One bounded exception (owner, 2026-12-07): the P8/P9 trial runner pushes
  `trial(<run id>)` request commits limited to `gitops/requests/` inside an
  approved window (SPEC-P8 D18).
- Commit and push only when the user explicitly requests them after reviewing the
  file list and verification result.
- Use the tiered verification model in `.agent/workflows/main-workflow.md`;
  infrastructure tests are not required to finish in five seconds.
- New technologies or scope changes require an ADR and must remain compatible
  with ver3 scope gates.

## 7. Planning granularity

Detail the current phase only; outline the next when useful. Task sizes and spec contents:
`.agent/skills/zero-drift-plan/SKILL.md`.
