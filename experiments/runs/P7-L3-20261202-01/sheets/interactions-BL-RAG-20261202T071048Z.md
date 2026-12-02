run_id: BL-RAG-20261202T071048Z  arm: baseline  path: RAG  official: false (P7 dry run)
operator: owner  recorder: Claude (from the owner's pasted terminal output)
T0 07:11:24Z  TEND 07:13:46Z  cycle 142 s  result PASS (probe 6/6)

| # | UTC | step | action | interactions | commands | automated | wait s | error / fix |
|---|---|---|---|---|---|---|---|---|
| - | 07:10:48 | 0 | variables (before T0, not counted) | 0 | 0 | 0 | | |
| - | 07:11:10 | 0 | read platform-config (before T0, not counted) | 0 | 0 | 0 | | |
| 1 | 07:11:24 | 1 | preflight: head-bucket, describe-secret, get deploy/sa/svc | 1 | 3 | 0 | | |
| 2 | 07:11:52 | 2 | tenant base checks | 1 | 3 | 0 | | runbook counts ClusterPolicy (0); Kyverno here uses ValidatingPolicy (3). Check wrong, guardrails present |
| 3 | 07:12:02 | 3 | create bucket + tagging | 1 | 2 | 0 | | |
| 4 | 07:12:21 | 4 | bootstrap Job (D8a) | 1 | 1 | 8 | | |
| 5 | 07:12:32 | 4 | wait Job + read log | 1 | 2 | 0 | ~10 | |
| 6 | 07:12:57 | 5 | SA, Deployment, Service | 1 | 1 | 3 | | |
| 7 | 07:13:46 | 6 | rollout status + probe | 1 | 2 | 0 | ~45 | |
| **Total to TEND** | | | | **7** | **14** | **11** | | |
| 8 | 07:14:12 | 8 | delete objects + window.sh cleanup | 1 | 3 | | | cleanup FAILED: RUN_ID not exported (runbook §0 does not export it). Schema, role, secret left; rerun needed |
| 9 | 07:14:3x | 8 | delete bucket | 1 | 3 | | | bucket gone (404) |
