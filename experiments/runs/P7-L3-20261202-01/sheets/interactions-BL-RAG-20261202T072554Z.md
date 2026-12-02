run_id: BL-RAG-20261202T072554Z  arm: baseline  path: RAG  official: false (P7 dry run), second RAG run
note: the owner reran the RAG runbook (intended: batch). Kept as a valid second sample.
T0 07:26:22Z  TEND 07:28:53Z  cycle 151 s  result PASS (probe 6/6)

| # | UTC | step | action | interactions | commands | automated | wait s | error / fix |
|---|---|---|---|---|---|---|---|---|
| - | 07:25:19 | 8 of run 1 | cleanup rerun with RUN_ID exported | (run 1) | 1 | 1 | | role, schema, secret dropped |
| 1 | 07:26:22 | 1 | preflight | 1 | 3 | 0 | | |
| 2 | 07:27:08 | - | off-runbook: batch AMI/subnet/SG read (CL empty) | 1 | 3 | 0 | | not part of the RAG runbook; harmless reads |
| 3 | 07:27:23 | 3 | bucket + tagging | 1 | 2 | 0 | | step 2 tenant check skipped this time |
| 4 | 07:27:34 | 4 | bootstrap Job | 1 | 1 | 8 | | |
| 5 | 07:27:45 | 4 | wait + log | 1 | 2 | 0 | ~10 | |
| 6 | 07:28:11 | 5 | SA, Deployment, Service | 1 | 1 | 3 | | |
| 7 | 07:28:53 | 6 | rollout + probe | 1 | 2 | 0 | ~40 | |
| **Total to TEND** | | | | **7** (6 on-runbook) | **14** | **11** | | |
