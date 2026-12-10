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
