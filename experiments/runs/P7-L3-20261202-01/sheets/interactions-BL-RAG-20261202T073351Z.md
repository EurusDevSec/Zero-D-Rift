run_id: BL-RAG-20261202T073351Z  arm: baseline  path: RAG  official: false, third RAG run (intended: batch)
T0 07:34:13Z  TEND 07:36:42Z  cycle 149 s  result PASS (probe 6/6)
Before it: run 2 cleanup 07:32:32Z (role, schema, secret dropped; bucket 404). Context renamed to zdr-eks 07:31:59Z (prompt no longer shows the ARN).

| # | UTC | step | action | interactions | commands | automated | error / fix |
|---|---|---|---|---|---|---|---|
| 1 | 07:34:13 | 1 | preflight | 1 | 3 | 0 | |
| 2 | 07:34:43 | - | off-runbook AMI/subnet/SG read | 1 | 3 | 0 | not part of RAG |
| 3 | 07:34:55 | 2 | tenant base check | 1 | 3 | 0 | ClusterPolicy count 0 (wrong check, see run 1) |
| 4 | 07:35:08 | 3 | bucket + tagging | 1 | 2 | 0 | |
| 5 | 07:35:22 | 4 | bootstrap Job | 1 | 1 | 8 | |
| 6 | 07:35:37 | 4 | wait + log | 1 | 2 | 0 | |
| 7 | 07:35:56 | 5 | SA, Deployment, Service | 1 | 1 | 3 | |
| 8 | 07:36:42 | 6 | rollout + probe | 1 | 2 | 0 | |
| **Total** | | | | **8** (7 on-runbook) | **17** (14 on-runbook) | **11** | |
