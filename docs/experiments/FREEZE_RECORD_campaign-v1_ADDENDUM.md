# Addendum to the freeze record `campaign-v1` (changes before the first official trial)

`FREEZE_RECORD_campaign-v1.md` stays exactly as tagged (`campaign-v1` → `648ce39`). This file lists every change made
after that tag and before the first official trial (EXPERIMENT_PLAN §12.2), and the facts that arrive later
(Bills). No change here touches the contract, a target, a timeout, a sample, the runner, the analysis, the cost
calculator, the profile or the pair mapping.

## A1. Window scripts refused P9 run ids (found 10/12)

Found by Claude on 10/12 while fixing A2: five window scripts accepted only P4–P8 run ids, so a window
`P9-L3-<date>-<nn>` could neither be built nor torn down. The freeze record (§2, §5) missed this.

| File | Before | After |
|---|---|---|
| `infra/p4-window/window.sh` | `^P[4-8]-L3-…` | `^P[4-9]-L3-…` |
| `infra/p6-window/window.sh` | `^P[6-8]-L3-…` | `^P[6-9]-L3-…` |
| `infra/p8-window/down.sh` | `^P8-L3-…` | `^P[89]-L3-…` |
| `infra/p8-window/drift-lab.sh` | `^P8-L3-…` | `^P[89]-L3-…` |
| `infra/p8-window/recovery-lab.sh` | `^P8-L3-…` | `^P[89]-L3-…` |

Tests:
- `infra/p8-window/tests/down_offline.sh` adds two cases: a P7 window id stops, a P9 window id runs. Result 23/23.
- `infra/p4-window/tests/cleanup_guard.sh` accepts P9 and refuses P3 and L2 ids. Result PASS.
- Mutation check: putting the old regex back makes one test FAIL in each file.
- The p6 `window.sh`, `drift-lab.sh` and `recovery-lab.sh` have no offline run-id test. Their changed line is the
  same pattern as the two tested files.

Owner decision 10/12, verbatim (choice on the question about this finding): "Nới regex, tag mới". The commit that holds
these fixes gets the annotated tag **`campaign-v1.1`**, on the owner's instruction after merge. From then on:
- the P9 gate check of freeze record §1 reads `git diff campaign-v1.1 HEAD -- …`;
- `campaign-v1.1` is `campaign-v1` plus A1–A3;
- the campaign name in the manifests stays `campaign-v1`.

## A2. Stale test expectation in `cleanup_guard.sh`

`infra/p4-window/tests/cleanup_guard.sh` still expected a P8 run id to be refused, although `window.sh` already
accepted P4–P8, so the test failed on `main`. Test-only fix, folded into A1. Owner 10/12: "Sửa luôn".

## A3. Read-only step at the start of window P9-1

SPEC-P8 P8-T0 leaves one P7 item: `export_metrics.sh` once with `includeIdle=true`, to compare OpenCost's own idle row
with `opencost_idle.py`. Owner 10/12: run it at the start of P9-1. It runs after the platform is healthy, before the
RAG warm-up. It is read only, is not a trial and changes no trial. It adds about 5 minutes to P9-1.

## A4. Bills for the two pilot windows of 09/12

Freeze record §6 uses estimates: window -01 about 1.9 USD, window -02 about 0.9 USD, remaining envelope about 75 USD.
The Bills reading replaces them here; §6 itself is not edited.

| Read | Value |
|---|---|
| Bills reading (owner, date) | PENDING |
| Gross for 09/12 windows | PENDING |
| Remaining envelope after P8 | PENDING |
| P9 go/no-go against the proposed 17 USD cap | unchanged until the reading |
