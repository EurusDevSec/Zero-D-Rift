run_id: BL-BATCH-20261202T074141Z  arm: baseline  path: batch  official: false (open)
T0 07:41:55Z  (kept: the failed launch below is part of the manual cost; the runbook-bug share is reported separately)
Before it: RAG run 3 cleanup 07:40:16Z (role, schema, secret dropped; bucket 404). One transient DNS timeout on the first kubectl discovery call; the deletes went through.

| # | UTC | step | action | interactions | commands | automated | error / fix |
|---|---|---|---|---|---|---|---|
| 1 | 07:41:41 | 0 | RUN, REQ, BKT vars | 1 | 0 | 0 | |
| 2 | 07:41:49 | 0 | queue URL from batch-config | 1 | 1 | 0 | |
| 3 | 07:41:55 | 1 | T0 + identity | 1 | 1 | 0 | |
| 4 | 07:42:10 | 1 | batch nodes 0, scaledjobs 0 | 1 | 2 | 0 | |
| 5 | 07:42:23 | 1 | queue 0 0 | 1 | 1 | 0 | |
| 6 | 07:42:41 | 2 | AMI (EC2NodeClass status), subnet, SG | 1 | 3 | 0 | runbook SSM path fixed in chat |
| 7 | 07:43:29 | 2 | user data heredoc | 1 | 1 | 0 | multi-line paste echoed with blank lines; file then deleted by step 8 |
| 8 | 07:43:35 | 2 | run-instances | 1 | 1 | 0 | FAIL ParamValidation: Windows aws.exe cannot open Git Bash /tmp path in file://; client-side, no instance created |
| 9 | 07:43:40 | 3 | node wait | 1 | 1 | 0 | no matching node (expected after 8) |
| | | | **runbook bug** | | | | fix: UD=$(cygpath -m "$(mktemp)"), one-line printf user data, tr -d '\r' on describe-cluster (CRLF) |
| 10 | 07:48:39 | 2 | user data (fixed one-line printf) | 1 | 2 | 0 | user data OK |
| 11 | 07:48:51 | 2 | run-instances (retry 1 of 1 allowed) | 1 | 1 | 0 | instance created 07:48:51Z (launch time 07:48:49Z) |
| 12 | 07:48:55 | 3 | node wait | 1 | 1 | 0 | FAIL: kubectl wait with a selector exits at once when no node matches yet (runbook bug 2) |
Observed by Claude (read-only, not owner effort): node registered NotReady 07:49:17Z, Ready by 07:49:30Z; labels pool=batch, role=baseline, m5.large, no Karpenter nodepool label; taint zero-drift.io/batch.
| 13 | 07:52:10 | 3 | node wait (rerun, node now exists) | 1 | 2 | 0 | Ready, taint batch, m5.large |
| 14 | 07:52:20 | 3 | SA role annotations | 1 | 2 | 0 | 1 1 |
| 15 | 07:52:33 | 4 | bucket + tagging (+export AWS_REGION) | 1 | 2 | 0 | bucket OK |
| 16 | 07:52:47 | 4 | submit Job | 1 | 1 | 0 | succeeded; queue 1 0; S3 submit-started, submitted |
| 17 | 07:53:00 | 4 | train Job | 1 | 1 | 0 | FAIL at start: FAIL_PROFILE must be one of normal, fail-always (runbook said "none"; runbook bug 3) |
| 18 | 07:53:05 | 4 | wait complete | 1 | 1 | 0 | hangs: --for=condition=complete never ends on a failed Job; owner waited ~7 min (detected by Claude 08:00:08Z) |
| 19 | ~08:01 | - | Ctrl+C wait, MFA refresh (rm + zdr-bootstrap) | 1 | 2 | 0 | remedial; MFA refresh is session upkeep |
| 20 | ~08:02 | 4 | delete failed train Job | 1 | 1 | 0 | remedial |
| 21 | ~08:02 | 4 | train Job FAIL_PROFILE=normal | 1 | 1 | 0 | created |
| 22 | 08:07:19 | 4 | wait (jsonpath condition) | 1 | 2 | 0 | SuccessCriteriaMet (Complete follows) |
| 23 | 08:07:30 | 5 | markers | 1 | 1 | 0 | 5/5 |
| 24 | 08:07:39 | 5 | checkpoints + queue | 1 | 2 | 0 | 11 ckpt, queue 0 0 |
| 25-26 | 08:08:01 | 5 | same two checks repeated | 2 | 3 | 0 | duplicate paste, same result |
Result section 5: PASS (5 markers, 11 checkpoints, queue 0 0). Credentials valid to 09:01:47Z.
| 27 | ~08:09:23 → 08:39:23 | 6 | hold 1,800 s (passive wait, display last showed 1776 s because it prints every 30 s) | 1 | 1 | 0 | |
| 28 | 08:43:13 | 7 | drain + terminate | 1 | 2 | 0 | shutting-down |
| 29 | 08:43:42 | 7 | wait terminated, delete node, T1 | 1 | 3 | 0 | T1 08:43:42Z |
| 30 | 08:44:02 | 7 | inventory | 1 | 2 | 0 | 0 0 |
| 31 | ~08:44:20 | 7 | bucket rm/delete, Jobs delete | 1 | 4 | 0 | train Job deleted; submit Job already gone |
T1 08:43:42Z. Cycle T0→T1 3707 s. EC2 07:48:49Z → 08:43:11Z, billed 3262 s On-Demand m5.large, variable_compute_usd 0.088935 (computed, D4).
