# Zero D-Rift Durable Memory

Store only facts and lessons likely to remain useful across phases. Current task
state belongs in `workflows/active_context.md`; raw evidence belongs in
`experiments/`.

## Durable project facts

- Owner: Lê Văn Hoàng; graduation project timeline ends with a release candidate
  by 01/11/2026 and defense preparation during November.
- Existing background: AWS CLF-C02, Kubernetes labs/small projects, and basic
  applied Terraform on AWS and DigitalOcean.
- Initial learning gaps explicitly reported: Crossplane and kro have not been used.
- Canonical implementation scope: `docs/de_cuong_tot_nghiep_ver3.md`.
- One EKS cluster, one AWS account/Region sandbox, two simulated tenants and two
  golden paths form the maximum PoC boundary.
- The project values reproducibility, honest failure reporting, cost control and
  the owner's ability to explain the system over technology count.
- Terraform/OpenTofu owns the initial VPC, EKS, OIDC, system node group,
  bootstrap IAM and baseline logging/budget foundation. Argo CD, kro and
  Crossplane run only after that cluster exists; no resource may be managed by
  both Terraform/OpenTofu and Crossplane without an explicit ownership handoff.
- RAGSandbox uses a pre-provisioned shared RDS with per-sandbox database/schema,
  database role and credential boundaries. Destructive recovery trials use a
  separate RDS PoC or clone so they cannot disrupt the shared demo database or
  mix recovery evidence with provisioning evidence.
- The parallel NCKH derivative studies Evidence-Graph-based Failure Localization
  over the RAGSandbox provisioning path. It is a separate research scope and does
  not expand an active implementation spec or authorize additional AWS spending.

## Durable agent-operation decisions

- The root `.agent/` directory is the self-contained project-state and workflow
  layer. The reusable framework source was removed after P0 initialization.
- Planning is rolling-wave: current phase detailed, later phases outcome-level.
- New technologies start in Coach/Pair mode.
- A claim becomes a result only after linked evidence exists.
- No automatic Git staging, commit, push, or paid AWS provisioning.

## Reusable failure record template

```markdown
### YYYY-MM-DD — Short failure name
- Context/phase:
- Expected:
- Actual:
- Evidence:
- Root cause status: suspected | confirmed
- Workaround/fix:
- Durable lesson:
```

## Window operations: lessons P2–P8 (durable, apply to every AWS window)

Each line: what went wrong → the rule that prevents it.

### Cost and teardown
- **05/12 forgotten teardown** (P8-L3-20261205-01, about 48 h idle, about 15–16 USD gross (Bills 10/12
  remainder estimate), replacing the pre-Bills estimate of 20–22; Budgets email found it)
  → a window never ends without teardown in the same session. If the owner must leave, tear down first and
  rebuild later (bring-up is about 30 min, cheaper than one idle night). Every window plan names a reminder
  before its hard stop. The `ExpiresAt` tag is passive: nothing enforces it (TTL reaper outside the cluster
  is future work).
- **Teardown is one script, not chat steps** (07/12, `down.sh`): runbook order (drift lab → recovery lab →
  RAG requests → NodePools and NodeClaims 0 → Kyverno → other apps → root → Argo CD → destroy → inventory),
  guards on MFA time, stop on any unreadable count, prints counts only. Resumable by step number.
- **Terraform output parsed by a script needs `-no-color`** (07/12: ANSI codes hid the `Plan:` line and
  the guard stopped a correct destroy).
- **Kyverno leaves 8 orphan webhooks every time** (25/11, 26/11, 07/12, G2) → the label delete and the
  recount to 0 are a fixed teardown step, still recorded as a finding.
- **Owner IP change blocks kubectl** (EKS public endpoint allowlist): update `endpoint_public_access_cidrs`
  in `run.tfvars` at every gate. If it already happened at teardown, a direct `terraform destroy` still
  works; record the skipped in-cluster steps.
- **Bills reminder dropped in P9** (11/12: `P9_WINDOW.md` §6 moved Bills to one 12/12 item, so the delayed
  inventory for P9-1 and P9-2 ran without asking the owner to read Bills; P3, P4, P7 and P8 runbooks had both)
  → the day after every window has two steps: delayed inventory (`down.sh 8 8`) and a reminder for the owner to
  read the Bills page (month total per service); Claude takes the change since the last reading. Bills has no
  split by day or `RunId` and Cost Explorer is outside the SPEC rule, so the EKS line (0.10 USD per cluster hour)
  is checked against the cluster hours; extra means something may be left. Never batch Bills to the end of a
  phase. Record only the numbers the owner pastes.

### MFA and long runs
- The MFA session lasts 1 h, but `credential_process` prompts about 15 min before expiry and commands
  hang. Usable time is about 45 min. Scripts check the cache expiry and refuse to start a step that
  cannot finish (`dry5.sh`: ≥ 1380 s per trial; teardown ≥ 2400 s, destroy ≥ 2100 s).
- **Queue the whole remaining run in one chained script before asking for an MFA refresh** (07/12: about
  30 min idle because the make-up and M1 trials were not queued). The owner refreshes only when no
  command is running.
- **The owner away means no MFA refresh** (pilot 09/12: owner out about 1.5 h, queue stopped twice on the
  MFA guard). Before the owner leaves, queue the automatic trials that fit the remaining MFA time.

### Scheduling (pilot 09/12, owner-approved)
- **The manual baseline arm (H5, about 70 min with the 30 min node hold) goes at the start of the window,
  right after the suite.** Never last: every delay (a hotfix, MFA lapsing while the owner is away, a bad
  launch) piles onto it, and the freeze-new-create rule then cuts it. On 09/12 it was dropped and pair
  `pilot-1` stayed INCOMPLETE.
- H5 baseline arm measured 09/12 (window -02): 45.7 min runner start to bundle, 41.2 min T0 to T1. P9 plans
  50 min. Refresh MFA right after the idle hold, before step 7: a 14:03 refresh had about 2 min left at 14:46.
- The owner types the manual runbook in their own terminal, not the app Terminal tab; they may run several
  steps in a row. Ask for the pasted output at the idle hold and fill the sheet from it; never copy a line
  that shows a node name.

### Harness and parsing
- Parse status by field, not by word order (07/12: `Synced=True Ready=True` vs `Ready=True Synced=True`
  stopped a dry run).
- A poll loop must measure its real cadence; a nominal 5 s poll ran at 7–8 s and missed a correction
  (`MUTATION_NOT_OBSERVED`). Excluded trials get a make-up, never a guessed time.
- Offline stubs do not run Windows-native tools: `export MSYS_NO_PATHCONV=1` in a runner broke the real
  `gitops/check.sh` it calls (pilot 09/12, F2). A pre-window dry run must call every external script once
  for real. Same again in window -02 (09/12): a gate script with that export made Windows `jq` fail inside
  `plan_assert.sh`. Never export it in a window script; set it only on a single call whose argument starts with `/` (as
  `inventory.sh` does for `/aws/eks`).
- Before saying a background trial died, read its events file, not `ps` (09/12: Git Bash `ps` did not
  list a running trial; the extra launch was refused by preflight, as designed).

### P9-1 (10/12): three operator errors and one harness defect, root-fixed before P9-2
Three of the four were repeats of a lesson already written above. A lesson in this file is not enough; each now has
a guard in code that refuses the wrong action.
- **MSYS paths, again.** (a) Claude's gate helper exported `MSYS_NO_PATHCONV=1` for the whole script, which broke
  `gitops/check.sh` (the 09/12 lesson above, repeated). (b) Claude passed the suite control file as `/c/...` to
  `run_trial.sh`; native jq could not open it, and suite 1 was excluded as `OPERATOR_PROTOCOL_VIOLATION`.
  (c) The frozen suite read its own `OUT` by path (`tests/isolation/run.sh` `finish()`), and suite 2 ended with exit 2
  after 82/82 cases passed. Fixes: the gate helper unsets the variable; `q.sh` converts every absolute path argument
  with `cygpath -m` and refuses a missing file before it takes a position (G2, G3); `finish()` reads `OUT` from stdin
  (addendum A7, tag `campaign-v1.2`, offline test `tests/isolation/finish_out_path_offline.sh`). A sweep of every frozen
  script the runner calls found no other match. **Rule:** in any script that may run under `MSYS_NO_PATHCONV=1`, a
  native tool (jq, python, terraform, aws `file://`) gets a file through stdin or a `cygpath -m` path, never a raw
  `/c/`, `/r/` or `/tmp/` path; a new script of that kind gets an offline test with an absolute path under that variable.
- **Never pipe the queue.** `q.sh ... | head -0` killed the queue by SIGPIPE after it had taken position 2. `q.sh`
  now refuses a pipe on stdout (G1); its output always goes to a file.
- **MFA refresh = remove the cache first.** A refresh at 09:31 did nothing: with more than 15 min left the AWS CLI
  reused the cached session. The only refresh command given to the owner is the canonical pair:
  `rm -f ~/.aws/cli/cache/*.json`, then
  `aws sts get-caller-identity --profile zdr-bootstrap --query Arn --output text | sed -E 's/[0-9]{12}/<ACCOUNT>/'`
  (`zdr-tf` wraps `zdr-bootstrap` through `credential_process`). Never a `zdr-tf`-only command.
- **`run.tfvars` belongs to the window.** The gate helper now stops unless `run_id` and `expires_at` in the
  git-ignored `run.tfvars` equal the window's `window.env`.
- **Tear down right after the last trial**, then write the evidence (P9-1 ended 2 h before its hard end; the evidence
  needs no cluster).

### P9-2 (10/12): a sweep limited to one folder missed the same bug
A1 widened the run-id guard to P9 in five `infra/` scripts; `gitops/tests/batch-suite.sh` kept `^P[6-8]`, so the H2
warm-up in P9-2 stopped at the runner preflight (`queue_empty=FAIL`). Even the A7 sweep read `batch-suite.sh`, but only
for the path bug. Fixed as addendum A8 (tag `campaign-v1.3`, offline test `gitops/tests/batch_suite_runid_offline.sh`).
**Rule:** a sweep for a bug class covers the whole tree (`infra gitops workloads experiments tests docs/runbooks`),
every file type, and every bug class already found in the same campaign, not only the folder where the bug showed up.
Before a window, every script the runner calls is run offline once with the window's own run id.

### P9-3 (12/12): order of runner, owner and MFA cost two pairs and one H2 trial
All three were Claude's operator errors, not code. They cost pair p4 (baseline excluded), pair p5 (cost null) and H2
13 (owner reclassified it `EVIDENCE_PIPELINE_FAILURE`). The repair is two reserve pairs and H2 21 in P9-R (addendum A9).
- **Runner READY first.** Claude cued the owner to type the baseline arm before starting the runner; the runner then
  saw T0 before its own preflight and wrote `OPERATOR_PROTOCOL_VIOLATION`. **Rule:** start `q.sh`, wait for
  `READY preflight PASS`, and only then cue "step 0 of `BASELINE_BATCH_MANUAL.md`".
- **Hold step 7 until MFA is fresh.** The owner skipped the refresh before step 7; the runner's cost collection right
  after T1 hit a credential error and the bundle kept `cost: null`. **Rule:** at step 6 of every baseline arm, give an
  explicit MFA cue and wait for "đã refresh" before step 7. A null cost is not repaired by a re-collect outside the
  bundle.
- **Never accept a refresh while a trial runs.** A refresh (cache `rm`) during H2 13 left the runner's `kubectl` on a
  credential prompt for 42 min, so `scale_down` failed after the node was long gone. **Rule:** before any MFA cue, check
  that no runner, `q.sh`, `kubectl` or `aws` process runs; if one does, tell the owner to wait. If the owner reports a
  refresh while one runs, warn at once.
- **Freeze-new-create cuts the last trials.** The queue stopped on MFA at 12:03Z; the refresh came at 12:39Z, after
  the latest H2 start of 12:34Z, so H2 20 and the make-up H2 21 moved to P9-R. **Rule:** near the end of a window,
  tell the owner the latest start time with the MFA cue.
- **A make-up arm cannot reuse a pair id.** Frozen `pair_rows` refuses two arms of the same kind in a pair. A failed
  pair is replaced by a reserve pair, never by a second arm.

### Process
- **Re-read the SPEC checklist before saying a step is not needed** (07/12: Claude said the M1 trial
  was unnecessary; SPEC P8-T2 C required it).
- **Say where an instruction comes from** (SPEC item, runbook, demo plan) when asking the owner to do
  something in a window, e.g. filming cues.
- During a window: no self-test or prediction questions; a prediction the owner skips is recorded
  "skipped by owner", never filled in.
- Push and PR creation need the owner's explicit go-ahead in that turn (07/12: denied without it).
- Evidence wording states only what was read: write "the lookups returned these calls", not claims
  about resources that were not queried.
