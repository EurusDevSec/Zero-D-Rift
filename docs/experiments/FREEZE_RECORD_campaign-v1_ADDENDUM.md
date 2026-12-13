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

The regex is widened to P9 only, not to `P[0-9]+`: P10 and P11 have no measured window.

Tests:
- `infra/p8-window/tests/down_offline.sh` adds four cases: P7, P10 and a malformed P9 id stop before any call; a
  P9 window id runs. Result 25/25.
- `infra/p4-window/tests/cleanup_guard.sh` accepts P7, P8 and P9, and refuses P3, P10 and L2 ids. Result PASS.
- Mutation check: putting the old regex back makes one test FAIL in each file.
- The p6 `window.sh`, `drift-lab.sh` and `recovery-lab.sh` have no offline run-id test. Their changed line is the
  same pattern as the two tested files.

Frozen blob changed: freeze record §1 names `infra/p8-window/down.sh` blob `c0322b892872`; after A1 it is
`0f50330d54e3`. The only changed line is the RUN_ID guard and its message. Runner `da4993621016`, analysis
`098276fff331`, cost `982a2d85ff48`, timeline `2a55d41b2a1f`, profile `70cf630cca30` and EXPERIMENT_PLAN
`e1ac31f9163d` are unchanged.

Diff check, 10/12: `git diff --stat campaign-v1 -- infra gitops/platform workloads experiments
docs/experiments/EXPERIMENT_PLAN.md` lists 7 files, 14 lines added and 7 removed. Every changed line is a RUN_ID
guard, a RUN_ID test case or the comment above them. No official trial has run on `campaign-v1`.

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
| Bills reading (owner, date) | Bills page, December 2026, read by the owner 10/12 about 04:37Z: net charges 0.00 USD, credits applied 21.19 USD |
| Gross for 09/12 windows | 2.17 USD: 21.19 now minus 19.02 on 08/12 (a remainder, not a per-window reading) |
| Estimate for the same windows | about 2.8 USD (1.9 + 0.9) |
| Remaining envelope after P8 | about 76 USD (100 − 2.39 to 27/11 − 21.19 for December) |
| P9 go/no-go against the proposed 17 USD cap | go: 17 USD leaves about 59 USD for P10–P11 |

Per service, credits applied (USD):

| Service | 08/12 | 10/12 | Change |
|---|---|---|---|
| EC2 | 10.91 | 11.86 | 0.95 |
| EKS | 5.61 | 6.08 | 0.47 |
| CloudWatch | 0.65 | 1.16 | 0.51 |
| RDS | 1.11 | 1.26 | 0.15 |
| VPC | 0.56 | 0.61 | 0.05 |
| Data transfer | 0.13 | 0.16 | 0.03 |
| Secrets Manager | 0.05 | 0.06 | 0.01 |
| S3 | 0.00 | 0.00 | 0.00 |
| **Total** | **19.02** | **21.19** | **2.17** |

Limits of this reading:
- Bills gives one figure per service per month. The change since 08/12 cannot be split between window -01 and
  window -02, and may still hold a part of 07/12 if the 08/12 reading lagged.
- Bills may lag up to a day; window -02 ended 15:11Z on 09/12, about 13.5 h before this reading.
- The 2.17 USD is below the 2.8 USD estimate, so the stack rate of about 0.5 USD/h in freeze record §6 is, if
  anything, high. §6 keeps it; the P9 plan stays on the safe side.
- CloudWatch rose 0.51 USD, about as much as EKS. Not split further; checked again after P9-1.

No Cost Explorer API was used.

## Approval of this addendum

Owner approval of A1–A3: **approved, received 2026-12-10T04:47:34Z** (UTC time Claude received the relay). Relayed by
the coordinating session; its question to the owner, verbatim: "Nhắn nó sửa số sự cố, rồi duyệt phụ lục và push
PR?"; owner's answer, verbatim: "Nhắn nó làm". The tag `campaign-v1.1` is created on the merge commit only after the
owner merges and instructs it.

Tag `campaign-v1.1` → `6956854` (merge of PR #142), created on the owner's instruction "Đã merge, gắn tag" (10/12).

## A5. Gate read, reserve and warm-up numbers (independent review 10/12)

Source: independent review by a separate Claude session, `docs/evidence/p8/P8-T5_INDEPENDENT_REVIEW_20261210.md`
(H1, M1, M2, L1–L4). A5 changes documents only: no frozen blob changes, so no new tag. Nothing has run on
`campaign-v1.1`.

**Gate read (H1, M2).** Freeze record §1 lists too few paths: `run_trial.sh` also runs `experiments/drift/`,
`experiments/recovery/`, `tests/isolation/run.sh`, `gitops/tests/batch-suite.sh` and `gitops/check.sh`, and the owner
types the manual baselines from three runbooks. From the first P9 gate on, the read is:

```bash
git diff --stat campaign-v1.1 HEAD -- infra gitops ':!gitops/requests' workloads experiments ':!experiments/runs' \
  tests docs/experiments/EXPERIMENT_PLAN.md 'docs/runbooks/BASELINE_*'
```

It must print nothing. On 10/12 it prints nothing against `origin/main`. Frozen blobs of the three runbooks, the same at
`campaign-v1` and `campaign-v1.1`:

| Runbook | Blob |
|---|---|
| `docs/runbooks/BASELINE_BATCH_MANUAL.md` | `9714e16299f7` |
| `docs/runbooks/BASELINE_RAG_MANUAL.md` | `dbd6bef780ae` |
| `docs/runbooks/BASELINE_INTERACTION_SHEET.md` | `5855eb536776` |

Stated limit, not fixed (a fix changes a frozen blob): `git_dirty` in the manifest covers `infra gitops workloads
experiments`, not `tests/` or `docs/runbooks/`. An uncommitted edit there gives `git_dirty=false`. The gate read above
covers committed changes only, so the P9 gate also checks that `git status --short -- tests docs/runbooks` is empty
before the first trial.

**Reserve pair numbers (M1).** Freeze record §5 gives the reserve arms n=6, 7, 8, which H2 trials in P9-2 already use.
`run_trial.sh` says a reserve arm takes a number no H2 trial uses; with the same number the request name, run id
suffix and batch bucket name repeat. New numbers, same tenants (the runner sets the tenant from the parity of N):

| Pair | Optimized arm, before | Optimized arm, A5 | Tenant |
|---|---|---|---|
| 6 | `H5_RESERVE_OPTIMIZED` n=6 | n=96 | `tenant-b` |
| 7 | `H5_RESERVE_OPTIMIZED` n=7 | n=97 | `tenant-a` |
| 8 | `H5_RESERVE_OPTIMIZED` n=8 | n=98 | `tenant-b` |

The baseline arms keep `BASELINE_BATCH_MANUAL` n=6, 7, 8 (a different experiment, run id `zdr-bl-…`). Pair ids,
arm order, trigger and stop rule are unchanged.

**Run ids and warm-up numbers (L1).** EXPERIMENT_PLAN §12.2 and §15.8 ask for planned run ids. A run id is
`zdr-<exp>-<start UTC>-<NNN>` (`run_trial.sh`), so only `NNN` can be planned; §5 tables are that plan. Warm-ups get
their own numbers, one per window, so no warm-up shares a suffix or a bucket name with a counted trial or another
window:

| Window | Warm-up (`WARMUP=1`, not counted) | N |
|---|---|---|
| P9-1 | RAG warm-up (`h1`) | 901 |
| P9-2 | batch warm-up (`h2`) | 902 |
| P9-3 | batch warm-up (`h2`) | 903 |
| P9-4 | declared H4 smoke (`h4`, M3) | 904 |
| P9-R | batch warm-up (`h2`) | 905 |

Node pools are not split by tenant, so the warm-up tenant does not matter.

**Replacements (L2).** A replacement takes the next unused number of the same parity from 21 up (H1, H2, H4) or from
6 up (H6), so it keeps the slot's tenant.

**P9-R warm-up (L3).** P9-R starts with the batch warm-up above, like every window (§15.8). Freeze record §6 P9-R
becomes up to 13 + 189 = 202 min plus 70 fixed, about 4.5 h and 2.6 USD; total with P9-R about 26 h and 14.6 USD,
still under the proposed 17 USD cap.

**Stale comments (L4).** `infra/p4-window/window.sh` ("the P4 to P7 prefixes are valid") and
`infra/p4-window/tests/cleanup_guard.sh` ("P8 or L2 ids stop") contradict the code next to them. Comment only; left
as is because a fix changes a frozen blob. Fix at the next material version.

## A6. SPEC-P8 §8 completion rule and the pilot gaps (independent review M5)

SPEC-P8 §8 wants a complete pilot bundle for every experiment and every EXPERIMENT_PLAN §2 precondition met before the
freeze. Three gaps remained when the owner approved the freeze record (§7 there lists them as risks):

| Gap | Mitigation in the P9 plan |
|---|---|
| The pilot suite bundle was quarantined (F4, fixed in PR #139 with an offline test) | the P9-1 suite is the first EKS run of the fix; a failed bundle is a failed trial, replaced in the same window |
| `BASELINE_RAG_MANUAL` never ran through the runner on EKS | the offline test covers the `batch` path of `baseline_manual` only, not `rag`; P9-1 runs the RAG baseline after H1, so a fault costs no H1 trial, and a failed bundle is replaced in the window |
| F1–F5 fixes never ran on EKS | the declared H4 smoke in P9-4 (N=904) and the warm-ups run each fixed path once before counted trials |

Owner decision on accepting these gaps as a deviation from §8: **accepted, 2026-12-10T05:42:34Z**. Question asked in
chat: should the three gaps be accepted as a recorded deviation from §8; answer, verbatim (option chosen): "Chấp nhận
(Recommended)".

## Approval of A5 and A6

Owner approval of A5–A6: **approved, 2026-12-10T05:42:34Z**. Answer, verbatim (option chosen on the question to approve
A5 and push the branch): "Duyệt, push PR (Recommended)". A5–A6 change documents only, so no new tag.

## A7. Suite reads its own output by path (window P9-1, 10/12): `campaign-v1.2`

A7 is the first change after official trials began. It is written here, not in a new freeze record, because it
touches only the isolation suite's final read and one stale runbook line. No H1–H6 code path changes.

**What happened.** `experiments/run_trial.sh` exports `MSYS_NO_PATHCONV=1` and calls the suite with
`OUT="$B/acceptance-suite.json"`, an absolute MSYS path (`/r/...`). `finish()` in `tests/isolation/run.sh` wrote
`$OUT` with a shell redirect (bash opens it, fine), then read it back with `jq ... "$OUT"`. Native jq on Git for
Windows gets the unconverted `/r/...` path and cannot open it. The first read (the summary line) exits 2, and
`set -e` ends the suite there with exit 2, after every case and the cleanup check had already passed. Suite 2 in
P9-1 (`zdr-suite-20261210T093252Z-002`) shows it: 82/82 enforced cases PASS, 0 skipped, last line of `suite.log`
`jq: error: Could not open file /r/...acceptance-suite.json`, bundle `FAILED_ACCEPTANCE` (`suite FAIL:exit=2`). The
P9-1 evidence names the second read (the eks "skipped == 0" check); it has the same fault and was never reached.

**Change.**

| File | Change | Blob before → after |
|---|---|---|
| `tests/isolation/run.sh` | the two `jq` reads in `finish()` take `< "$OUT"` (stdin) instead of a path argument | `42c2494ffa91` → `6e017b818eaf` |
| `docs/runbooks/BASELINE_RAG_MANUAL.md` | line 206: `window.sh` accepts run ids up to `P9-L3-*` (A1), not `P7-L3-*`. Text only; no command changes | `dbd6bef780ae` → `8df645fbb28a` |
| `tests/isolation/finish_out_path_offline.sh` | new offline test | new |

The test takes `finish()` verbatim from `run.sh` and runs it with an absolute POSIX `OUT` and
`MSYS_NO_PATHCONV=1`. Three cases: all PASS gives `RESULT: PASS`; a skipped case in eks mode still fails; a failed
case still fails. Result after the fix: 3/3 PASS. Mutation check: with the pre-A7 `run.sh` (`RUN_SH=<old copy>`) all
3 fail on Git for Windows, each with exit 2 at the summary read, as suite 2 did. The test runs `finish()` under
`set -e`, like `run.sh`. On
Linux or macOS the path form is harmless, so the test passes there before and after.

**Same bug class elsewhere (sweep, 10/12).** Every frozen script that `run_trial.sh` runs for P9-2 to P9-4 was read
for a native `jq`, `python`, `terraform`, `kubectl -f` or `aws file://` given an absolute MSYS path:
`run_trial.sh` (all `python` calls use `cygpath -m`; jq reads use stdin or write by redirect),
`gitops/tests/batch-suite.sh` (converts `OUT` with `cygpath -m`, line 39), `experiments/lib/collect_timeline.sh`
(`pyp`), `experiments/drift/observe.sh` and `mutate.sh` (`wp`, stdin), `experiments/recovery/recover.sh` (stdin),
`infra/p4-window/window.sh`, `infra/p6-window/window.sh`, `infra/p8-window/drift-lab.sh`, `recovery-lab.sh`
(relative `TF=infra/terraform`; no file path to a native tool), and `BASELINE_BATCH_MANUAL.md` (already
`cygpath -m` for the `file://` user data). No other match. `finish()` was the only place.

**Unchanged.** Runner `da4993621016`, the contract, every target, timeout and sample, the analysis, the cost
calculator, the profile, the pair mapping, the H1–H6 code paths and `BASELINE_BATCH_MANUAL.md` /
`BASELINE_INTERACTION_SHEET.md`. Only `ISOLATION_SUITE` calls `finish()`. RAG manual baseline runs n=1–5 typed on
10/12 followed the same commands; line 206 is an explanation under step 8, not a command.

**Tag and campaign name.** The merge commit that holds A7 gets the annotated tag **`campaign-v1.2`**, on the owner's
instruction after merge, the same way as `campaign-v1.1`. From then on the gate read (A5) is
`git diff --stat campaign-v1.2 HEAD -- …` and must print nothing. The manifests keep `CAMPAIGN=campaign-v1`:
- A1 set the rule: a version tag that fixes a harness defect without touching the contract keeps the campaign name.
- Every manifest already records its Git revision, so a reader can tell which trials ran on `campaign-v1.1` and
  which on `campaign-v1.2`.
- The P9-1 H1 and RAG manual trials used no code that A7 changes. Splitting the campaign would cut one dataset in two
  for a change that cannot move any of their numbers.
- EXPERIMENT_PLAN §11 asks for a new contract or dataset version only when an exclusion reason appears after
  collection. A7 adds no exclusion reason.

**Suite rerun.** One official suite (×1) runs at the start of P9-2, right after `up.sh` and the suite control phase,
on `campaign-v1.2`. It is the suite trial the analysis counts.

**Suite 1 and suite 2 classification.** Owner decision, 2026-12-10T11:40:49Z, option chosen in chat on the question how to record
suite 2: "Loại, ghi lỗi pipeline (Recommended)".

| Trial | Window | Classification | Reason |
|---|---|---|---|
| suite 1 `zdr-suite-20261210T080340Z-001` | P9-1 | EXCLUDED `OPERATOR_PROTOCOL_VIOLATION` | control file passed as `/c/...` by the operator; owner approval 08:50:25Z "Duyệt, MFA xong"; audit record: P9-1 evidence, deviation 3 |
| suite 2 `zdr-suite-20261210T093252Z-002` | P9-1 | EXCLUDED `EVIDENCE_PIPELINE_FAILURE` | the harness could not read its own output file (this A7); not the system under test. Its 82/82 case results are cited as supporting evidence only |
| suite 3 | P9-2 | the counted suite trial | rerun on `campaign-v1.2` |

The ledger reports the suite as attempted 3, included 1, excluded 2, each with its reason (EXPERIMENT_PLAN §11). Both
exclusions are approved by the owner before primary analysis. The manifests are not edited; the analysis applies these
codes from this record.

## Approval of A7

Owner approval of A7: **approved, 2026-12-10T11:40:49Z**. Option chosen in chat on the question to approve A7 (the `run.sh` stdin
fix, the offline test, runbook line 206, the `campaign-v1.2` tag plan), the P9-2 request and the lessons, and push the
branch: "Duyệt, push PR (Recommended)". The tag `campaign-v1.2` is created on the merge commit only after the owner
merges and instructs it.

## A8. Batch suite refused P9 run ids (window P9-2, 10/12): `campaign-v1.3`

**What happened.** In window `P9-L3-20261210-02`, after suite 3 passed, the H2 warm-up (position 2,
`zdr-h2-20261210T125902Z-902`, `WARMUP=1`) stopped at the runner preflight (§4.2, state `batch_optimized`):
`queue_empty=FAIL:FAIL  export RUN_ID=P<6-8>-L3-YYYYMMDD-NN`. The runner reads the queue with
`gitops/tests/batch-suite.sh stats`, and that script's eks run-id guard still accepted only P6–P8. A1 widened the
same guard in five `infra/` scripts and missed this one, because the A1 sweep covered `infra/` only. Every H2, H5 pair
and batch baseline preflight calls it, so no batch trial of any kind could start in P9. No official batch trial ran
before the fix; the warm-up bundle keeps its code `SAFETY_ABORT_BEFORE_T0`.

**Change.**

| File | Change | Blob before → after |
|---|---|---|
| `gitops/tests/batch-suite.sh` | line 34: `^P[6-8]-L3-…` → `^P[6-9]-L3-…` (P9 only, as A1) | `3cc9282032f7` → `1d5b9ebfe56d` |
| `gitops/tests/batch_suite_runid_offline.sh` | new offline test | new |

The test runs the suite in eks mode with no phase, so an accepted id ends at the usage text before any kubectl call.
Eight cases: P6, P8 and P9 window ids accepted; P5, P10, a short date, an L2 id and an empty id refused. Result 8/8
PASS. Mutation check: with the pre-A8 file (`SUITE=<old copy>`) the P9 case fails (7/8).

**Same bug class (sweep of the whole tree, 10/12).** Every run-id guard in `infra`, `gitops`, `workloads`,
`experiments`, `tests` and `docs/runbooks`, in shell, Python and YAML, was read for a range that stops below P9:
- `infra/p4-window/window.sh` `P[4-9]`, `infra/p6-window/window.sh` `P[6-9]`;
- `infra/p8-window/down.sh`, `drift-lab.sh`, `recovery-lab.sh` `P[89]`;
- `experiments/run_trial.sh` `P[0-9]+`, `collect_timeline.sh` and `export_metrics.sh` any id;
- no Kyverno or RGD rule matches a run-id pattern.
No other match. `batch-suite.sh` was the only place.

**Why in the window.** SPEC-P9 D3 says a harness defect is fixed in a new campaign version, not inside the run. The
owner chose to make that new version now, inside P9-2, and not to tear down and repeat the window:
- no official batch trial had started, so all twenty H2 trials and every H5 pair run on one code version;
- suite 3, the only official trial of this window so far, does not call `batch-suite.sh`;
- after the merge the gate's Git steps run again against the new tag before the next trial.

**Unchanged.** Runner `run_trial.sh`, the contract, every target, timeout and sample, the analysis, the cost
calculator, the profile, the pair mapping and every H1–H6 code path. `batch-suite.sh` changes on one line, the guard.

**Tag and campaign name.** The merge commit gets the annotated tag **`campaign-v1.3`** after the owner merges and
instructs it. The gate read (A5) becomes `git diff --stat campaign-v1.3 HEAD -- …`. Manifests keep
`CAMPAIGN=campaign-v1`, by the A1 and A7 rule: the guard cannot move any number.

## Approval of A8

Owner decision, **2026-12-10T13:02:30Z** (UTC time Claude recorded the answer): option chosen in chat on the question to fix the
guard tonight inside P9-2 or tear down and run batch the next day: "Sửa ngay tối nay". That option named the A8
change, the offline test, the owner's merge, the tag `campaign-v1.3` and a fresh gate before the next trial.

## A9. Window P9-3: classifications and plan changes (12/12)

A9 records facts and owner decisions from window `P9-L3-20261212-01` (evidence
`docs/evidence/p9/P9-T3_WINDOW_20261212.md`). It changes no file in the frozen paths. There is no new tag, and no
bundle is edited.

**Classifications.**

| Trial | Manifest (runner) | Classification for analysis | Source |
|---|---|---|---|
| baseline 4 `zdr-bl-20261212T082749Z-004` (p4) | EXCLUDED `OPERATOR_PROTOCOL_VIOLATION`, checks 10/10 PASS | same | runner: T0 07:45:26Z is before its preflight 08:27:49Z. Claude cued the owner before starting the runner |
| baseline 5 `zdr-bl-20261212T083003Z-005` (p5) | INCLUDED, `MATCHED`, cost null (`cost_calc refused`) | same | the runner's cost collection hit a credential error at about 09:30:05Z |
| H2 13 `zdr-h2-20261212T094501Z-013` | FAILED_ACCEPTANCE (`scale_down`), INCLUDED | EXCLUDED `EVIDENCE_PIPELINE_FAILURE` (EXPERIMENT_PLAN §11.2) | owner decision below |

Facts behind the H2 13 decision:
- the owner refreshed MFA at 09:51Z while the trial ran;
- the runner's `kubectl get nodeclaims` hung on a credential prompt from 09:50:51Z to 10:32:56Z;
- the first Job completed at about 09:51Z, and KEDA created a second Job at 09:52:07Z (complete 09:53:12Z);
- the node was gone at about 09:57Z;
- the runner logged `job_complete` 10:32:56Z and then `scale_down` FAIL.

The failed check comes from the stalled collector, not from the system under test.

**H5 pairs** (frozen `trial.py` `pair_rows`, unchanged):
- p4 has class `SPOT` with `official=false`, because its baseline arm is excluded. It is not `INCOMPLETE`.
- p5 is `INCOMPLETE`, because the baseline cost is null.

So three official `SPOT` pairs exist (p1–p3).

The baseline 5 cost was re-collected read-only at 09:33Z, with the commands of `run_trial.sh` `baseline_cost`:
1 instance, m5.large On-Demand, 0.065243 USD gross. The result stays in the raw folder (`recollect-bl5/`) as
supporting evidence only. It does not change p5.

A second baseline arm on p4 is refused by `pair_rows` (line 473: "give a make-up arm a new pair id"). Claude
stopped and reported (SPEC-P9 D3).

**Plan changes.**

| Change | Freeze | Now | Decision |
|---|---|---|---|
| Reserve pair 6 | P9-R | moved into P9-3, then back to P9-R before it ran | owner 08:37:33Z "Cặp 6 trong P9-3"; owner 10:35:27Z "h2 14–20, cặp 6 để P9-R" |
| Reserve pairs in P9-R | only when triggered | pairs 6 and 7 run, one for p4 (not counted) and one for p5 (`INCOMPLETE`) | owner 11:38:37Z (relayed by the coordinator) "Chọn cách 1, nhắn nó chạy 2 cặp dự phòng ở P9-R" |
| H2 13 make-up | – | H2 21, tenant-a (A5 L2: next unused odd number from 21) | owner 11:44:07Z, verbatim below |
| H2 20 and H2 21 | H2 20 in P9-3 | both in P9-R | not decided by anyone: `q.sh` refused H2 20 at 12:39:03Z (freeze-new-create, latest start 12:34Z) |
| P9-R run id | `P9-L3-20261212-01` (`P9_WINDOW.md` §5) | a new id in the P9-R request | P9-3 ran a day late and used that id |

H2 13 decision, verbatim: "Xếp h2 13 là EVIDENCE_PIPELINE_FAILURE (node đã tắt 09:57Z, runner treo do MFA), ghi ngay
vào times.txt; chạy bù h2 21 sau h2 20".

After pairs 6 and 7, only pair 8 is left in reserve. The stop rule is unchanged: no pair after five `SPOT` pairs, and
none after pair 8. Arm order and tenants stay as A5: pair 6 `h5_pair 96 p6 reserve` (tenant-b) first, then baseline
6; pair 7 baseline 7 first, then `h5_pair 97 p7 reserve` (tenant-a).

**Baseline tenant.** Freeze record §5 says "Manual baselines use `tenant-a`". The batch baseline arms ran in the
tenant of their pair: p2 (P9-2, `P9_WINDOW.md` §1c) and p5 (P9-3) in tenant-b, the others in tenant-a. This record
keeps that rule for P9-R: baseline 6 in tenant-b, baseline 7 in tenant-a.

**Operator errors (Claude).**
1. Baseline 4: cued the owner before the runner was READY.
2. Baseline 5: did not hold step 7 until the owner had refreshed MFA.
3. H2 13: accepted an MFA refresh while a trial was running (`P9_WINDOW.md` §4: refresh only when no command runs).

Rules kept to the end of P9:
- the runner is READY before the owner types T0;
- before any MFA cue, check that no runner, `q.sh`, `kubectl` or `aws` process runs;
- warn at once if the owner refreshes while one runs;
- give an explicit MFA cue at step 6 of every baseline arm.

**Analysis.** As with A7, the manifests are not edited, and the analysis applies the H2 13 code from this record.
`trial.py` today reads only the manifests: it has no input for A7 or A9 codes. How P9-T5 applies them is an owner
decision at P9-T5.

## Approval of A9

Owner approval of A9: **approved, 2026-12-12T13:25:24Z** (UTC time Claude recorded the answer). Answer in chat,
verbatim: "duyệt a9". A9 records decisions already taken in the window; the approval covers the classification table,
the plan changes and the baseline tenant rule above. The same message chose P9-R as the first window of 13/12 ("tôi
duyệt p9 r trước"); the P9-R window itself still needs its own approval with a cap.

## A10. P9-4 split, warm-up 906, make-up numbers and the H4 stop rule (13/12)

A10 records facts and owner decisions from the two P9-4 windows `P9-L3-20261213-01` and `P9-L3-20261213-02`
(evidence `docs/evidence/p9/P9-T4_WINDOW_20261213.md` and `P9-T4_WINDOW_20261213-02.md`). Like A9 it changes no file
in the frozen paths. There is no new tag, and no bundle is edited.

**Plan changes.**

| Change | Freeze | Now | Decision |
|---|---|---|---|
| Order inside P9-4 | H4 n=1…20, then H6 n=1…5 (§5) | H6 1–5 (and the make-up) before the rest of H4 | owner 2026-12-12T23:01:43Z "H6 trước" |
| Rest of H4 | in P9-4 | H4 3–20 moved to a new window `P9-L3-20261213-02` | owner 2026-12-13T00:28:27Z "B, teardown luôn"; the new window approved 2026-12-13T03:00:55Z |
| Warm-up of the new window | none planned (A5 L1 lists 901–905) | `h4 906` M3, `WARMUP=1`, not counted (freeze §5: every window starts with one warm-up per blueprint) | in the approved request |
| H4 stop rule | none | the queue stops and Claude asks the owner after 3 `MUTATION_NOT_OBSERVED` in the window; the rule and the runner are not changed | in the approved request; it did not fire (1 in the window) |

**Make-up numbers** (A5 L2: next unused number of the same parity, from 21 up for H4, from 6 up for H6).

| Excluded trial | Make-up as run | A5 L2 number | Note |
|---|---|---|---|
| H4 2 (even), `EVIDENCE_PIPELINE_FAILURE` | H4 22 | H4 22 | first P9-4 evidence wrote H4 21; corrected |
| H4 13 (odd), `EVIDENCE_PIPELINE_FAILURE` | H4 21 | H4 21 | — |
| H6 3 (odd), `SAFETY_ABORT_BEFORE_T0` | H6 6 | H6 7 | numbering deviation only: H6 bundles have no tenant (`tenant_alias` none), so no slot tenant and no data change; bundle `zdr-h6-20261213T002842Z-006` keeps its name and number |

**H4 exclusions.** H4 2 and H4 13 have the same cause: the platform reverted the M3 drift within about 1 s, between
two 5 s polls, so every poll read `desired=true` and the frozen runner rule
`MUTATION_NOT_OBSERVED -> EXCLUDED (EVIDENCE_PIPELINE_FAILURE)` applied. The manifests are not edited. H4 ends with
20 INCLUDED, 2 EXCLUDED and 2 warm-ups (904, 906).

## Approval of A10

Owner approval of A10: **approved, 2026-12-13T08:37:42Z** (UTC time Claude recorded the answer). Answer in chat,
verbatim: "duyệt a10". A10 records decisions already taken in the two windows; the approval covers the plan changes,
the make-up numbers (including the H6 numbering deviation) and the H4 exclusions above.
