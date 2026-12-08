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

Learning supports delivery instead of replacing it. Use focused micro-labs and
teach-back for the concepts needed to operate and defend the result, while keeping
the main path aimed at the first working Golden Path rather than perfecting the
platform or documentation indefinitely.

## 1. Adaptive session hydration

Context is a bounded working set, not an archive. Start with the smallest
verified state needed for the request, then expand according to task and risk.

At the beginning of a new session:

1. Read `.agent/workflows/active_context.md`.
2. Check `git status --short` and `git rev-parse HEAD`; live Git overrides any
   checkpoint snapshot.
3. Read the `current_learning` file referenced by active context. Do not load the
   full learning log unless the task is a learning review or historical audit.
4. Identify the user intent, current task and risk before loading more context.
5. For planning, build, review or verification, read the active spec sections
   governing the current task, its acceptance criteria and negative boundaries.
   Read the full spec when phase-wide or L3/L4 decisions require it.
6. Read only the ADRs and project documents required by that task. Do not scan
   history, `docs/archive/` or non-canonical governance records unless requested.

Follow `.agent/references/context-governance.md` for expansion, contraction and
freshness rules. Do not claim hydration has a fixed token count, cache discount
or duration.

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
- Load context progressively. A simple question should not trigger the same reads
  as an AWS apply, recovery trial or phase audit.
- Use one chat per coherent outcome, normally one parent task. Compact only when
  continuing the same outcome; checkpoint and start a new chat when the outcome
  or scope changes.

## 4. Command router

| User intent | Read and follow |
|---|---|
| `/init`, `start`, `đầu ngày` | `.agent/skills/zero-drift-init/SKILL.md` |
| `/resume`, `continue`, `tiếp tục` | `.agent/skills/zero-drift-resume/SKILL.md` |
| `/hydration-test candidate`, `/hydration-test evaluator` | `.agent/skills/zero-drift-hydration/SKILL.md` |
| `/learn`, `học`, `micro-lab`, `grill-me` | `.agent/skills/zero-drift-learn/SKILL.md` |
| `/dojo`, `playground`, `practice`, `drill` | `.agent/skills/zero-drift-dojo/SKILL.md` |
| `/spec`, `/plan`, `kế hoạch`, `chia task` | `.agent/skills/zero-drift-plan/SKILL.md` |
| Terraform/HCL, `.tftest.hcl`, state or plan review | `.agent/skills/zero-drift-terraform/SKILL.md` |
| `/test`, `/verify`, `kiểm thử` | `.agent/skills/zero-drift-verify/SKILL.md` |
| `/save`, `checkpoint`, `cuối ngày` | `.agent/skills/zero-drift-checkpoint/SKILL.md` |

For build, review, and ship requests, follow
`.agent/workflows/main-workflow.md` and the active spec. Do not infer permission
to deploy paid AWS resources from a planning or learning request.

Codex and Claude share that workflow's coordination rules. Claude's entrypoint
is `CLAUDE.md`; live Linear routing is `.agent/docs/LINEAR_DELIVERY.md`.

## 5. Learning-aware delivery

Every feature follows:

`Learn -> Micro-lab -> Design -> Spec -> Build -> Verify -> Explain -> Document -> Checkpoint`

Use one of three collaboration modes:

- **Coach:** default for an unfamiliar technology; explain and guide a small lab.
- **Pair:** implement an approved, bounded change and explain each design choice.
- **Executor:** only for mechanical work after architecture and acceptance tests
  are understood and approved.

Crossplane, kro, KEDA, Karpenter, IRSA, and recovery work begin in Coach or Pair
mode. A feature can be functionally complete while its learning gate remains open.

## 6. Safety and evidence

- Never hard-code AWS credentials, tokens, account identifiers, or private data.
- Never create paid AWS infrastructure without an explicit task and cost check.
- Never record `PASS`, a metric, or a cost result without command/run evidence.
- Never discard failed experiment trials; record exclusions with a reason.
- Never run `git add .`, auto-commit, auto-push, or push directly to `main`.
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

- Roadmap: all remaining phases through the current canonical rebaseline (now
  early December 2026), with outcome and exit criteria.
- Detailed spec: current phase only; outline the next phase when useful.
- Parent task: normally 2–4 focused hours.
- Subtask: normally 15–60 minutes with an observable result.
- Each spec includes learning objectives, negative boundaries, cost impact,
  verification evidence, and teach-back questions.
