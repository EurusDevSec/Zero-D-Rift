# Phiếu baseline batch, window P9-L3-20261212-01, pair p5, n=5 (BASELINE_INTERACTION_SHEET.md). Giờ UTC. CLOSED

baseline_run_id: BL-BATCH-20261212T084354Z
tenant: tenant-b
T0_utc: 2026-12-12T08:44:04Z
node_ready_utc: 2026-12-12T08:48:16Z
job_created_utc: 2026-12-12T08:49:23Z
training_started_utc: 2026-12-12T08:49:29Z
job_complete_utc: 2026-12-12T08:54:32Z
idle_start_utc: 2026-12-12T08:55:18Z
idle_end_utc: 2026-12-12T09:25:24Z
T1_utc: 2026-12-12T09:28:30Z
markers: 5
checkpoints: 11
queue_after: 0 0
inventory_after: 0 0
result: PASS

| # | UTC | Bước runbook | Lệnh / hành động (không ID, không ARN) | interactions | commands | automated actions | wait (s) | lỗi / cách sửa |
|---:|---|---|---|---:|---:|---:|---:|---|
| 1 | 08:43:44 | 0 Biến | `cd` && `export AWS_PROFILE AWS_REGION CL T=tenant-b` | 1 | 2 | 0 | 0 | |
| 2 | 08:43:53 | 0 Biến | `echo $T` → tenant-b (extra check by owner) | 1 | 1 | 0 | 0 | |
| 3 | 08:43:55 | 0 Biến | `RUN=…; REQ=…; BKT=…; echo` | 1 | 4 | 0 | 0 | |
| 4 | 08:44:02 | 0 Biến | `QURL=$(kubectl get cm batch-config …)`; `echo "queue OK"` | 1 | 2 | 0 | 0 | |
| 5 | 08:44:07 | 1 Preflight (T0) | `T0=…; echo`; `aws sts get-caller-identity` (masked) | 1 | 3 | 0 | 0 | |
| 6 | 08:44:32 | 1 Preflight | `kubectl get nodes -l pool=batch \| wc -l`; `kubectl get scaledjob -A \| wc -l` → 0, 0 | 1 | 2 | 0 | 0 | |
| 7 | 08:44:37 | 1 Preflight | `aws sqs get-queue-attributes` → 0 0 | 1 | 1 | 0 | 0 | |
| 8 | 08:44:47 | 2 Node On-Demand | `AMI=…; SUB=…(Subnets[0]); SG=…`; `echo "inputs OK"` | 1 | 4 | 0 | 0 | |
| 9 | 08:44:54 | 2 Node On-Demand | user data: `describe-cluster` → `printf` → file; `grep` → "user data OK" | 1 | 4 | 0 | 0 | |
| 10 | ~08:45 | 2 Node On-Demand | `aws ec2 run-instances` m5.large (tags RunId, role=baseline) | 1 | 2 | 0 | 0 | InsufficientInstanceCapacity m5.large in the subnet's AZ (us-east-1a); no instance created; user data file removed by the same line. Time: no prompt in the paste |
| 11 | 08:46:55 | 2 Node On-Demand (retry) | `SUB=…` re-picked with `availability-zone=us-east-1b` (owner pre-approval for P9-3); `echo "subnet 1b OK"` | 1 | 2 | 0 | 0 | remedial: retry 1 of 1 after the capacity error (runbook §2 allows one retry) |
| 12 | 08:47:34 | 2 Node On-Demand (retry) | user data again (`describe-cluster` → `printf` → file; `grep`) → "user data OK" | 1 | 4 | 0 | 0 | remedial: the file was removed by row 10 |
| 13 | 08:47:43 | 2 Node On-Demand (retry) | `aws ec2 run-instances` m5.large → instance created 08:47:43Z | 1 | 2 | 0 | 0 | remedial |
| 14 | 08:48:44 | 3 Node join | `until kubectl get nodes …`; `kubectl wait … Ready` → Ready, taint batch, m5.large | 1 | 3 | 0 | 15 | |
| 15 | 08:48:56 | 3 Node join | `kubectl get sa batch-train`, `batch-submit` annotations → 1, 1 | 1 | 2 | 0 | 0 | |
| 16 | 08:49:04 | 4 Bucket/message/Job | `aws s3api create-bucket` && `put-bucket-tagging` → bucket OK | 1 | 2 | 0 | 0 | |
| 17 | 08:49:14 | 4 Bucket/message/Job | `kubectl apply` submit Job (heredoc) → created 08:49:13Z | 1 | 1 | 1 | 0 | |
| 18 | 08:49:23 | 4 Bucket/message/Job | `kubectl apply` train Job (heredoc); `echo job_created_utc` | 1 | 2 | 1 | 0 | |
| 19 | 08:54:40 | 4 Bucket/message/Job | `kubectl wait` job (first condition) → job OK (SuccessCriteriaMet) 08:54:32 | 1 | 4 | 0 | 311 | |
| 20 | 08:54:59 | 5 Kiểm kết quả | `list-objects-v2` markers → 5; `TRAINING_STARTED` LastModified | 1 | 2 | 0 | 0 | |
| 21 | 08:55:09 | 5 Kiểm kết quả | `list-objects-v2` ckpt → 11; `sqs get-queue-attributes` → 0 0 | 1 | 2 | 0 | 0 | |
| 22 | 09:25:24 | 6 Idle window | `IDLE0=…`; `while` loop 1,800 s (passive) | 1 | 1 | 0 | 1806 | time = idle_end (no prompt in the paste) |
| 23 | 09:27:36 | 7 Trả node | `kubectl drain -l role=baseline`; `aws ec2 terminate-instances` → shutting-down | 1 | 2 | 0 | 0 | MFA not refreshed before step 7 (cue given, skipped) |
| 24 | 09:28:30 | 7 Trả node (T1) | `aws ec2 wait instance-terminated` && `kubectl delete node`; `T1=…; echo` | 3 | 4 | 0 | 43 | CLI asked for the MFA code mid-command (session < 15 min left); first code had 7 digits and was rejected (ValidationError), second code accepted; chain continued |
| 25 | 09:28:43 | 7 Inventory | `describe-instances` + `describe-volumes` by RunId → 0 0 | 1 | 3 | 0 | 0 | |
| 26 | 09:28:43+ | 7 Dọn | `s3 rm --recursive` && `delete-bucket` && `delete job` ×2; `unset IID` | 1 | 5 | 0 | 0 | both jobs deleted; bucket head 404 and jobs 0 0 checked by Claude at 09:29:37 |
