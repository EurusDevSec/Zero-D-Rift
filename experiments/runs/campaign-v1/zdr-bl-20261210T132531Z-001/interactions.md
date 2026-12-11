# Phiếu baseline batch, window P9-L3-20261210-02, pair p1, n=1 (BASELINE_INTERACTION_SHEET.md). Giờ UTC.

baseline_run_id: BL-BATCH-20261210T132816Z
tenant: tenant-a
T0_utc: 2026-12-10T13:28:35Z
node_ready_utc: 2026-12-10T13:50:25Z
job_created_utc: 2026-12-10T13:52:09Z
training_started_utc: 2026-12-10T13:52:17Z
job_complete_utc: 2026-12-10T13:57:20Z
idle_start_utc: 2026-12-10T13:59:37Z
idle_end_utc: 2026-12-10T14:29:44Z
T1_utc: 2026-12-10T14:31:31Z
markers: 5
checkpoints: 11
queue_after: 0 0
inventory_after: 0 0
result: PASS

| # | UTC | Bước runbook | Lệnh / hành động (không ID, không ARN) | interactions | commands | automated actions | wait (s) | lỗi / cách sửa |
|---:|---|---|---|---:|---:|---:|---:|---|
| 1 | 13:28:12 | 0 Biến | `cd` && `export AWS_PROFILE AWS_REGION CL T` | 1 | 2 | 0 | 0 | |
| 2 | 13:28:16 | 0 Biến | `RUN=…; REQ=…; BKT=…; echo` | 1 | 4 | 0 | 0 | |
| 3 | 13:28:21 | 0 Biến | `QURL=$(kubectl get cm batch-config …)`; `echo "queue OK"` | 1 | 2 | 0 | 0 | |
| 4 | 13:28:35 | 1 Preflight (T0) | `T0=…; echo`; `aws sts get-caller-identity` (masked) | 1 | 3 | 0 | 0 | |
| 5 | 13:28:51 | 1 Preflight | `kubectl get nodes -l pool=batch \| wc -l`; `kubectl get scaledjob -A \| wc -l` → 0, 0 | 1 | 2 | 0 | 0 | |
| 6 | 13:29:02 | 1 Preflight | `aws sqs get-queue-attributes` → 0 0 | 1 | 1 | 0 | 0 | |
| 7 | 13:30:04 | 2 Node On-Demand | `AMI=…; SUB=…(Subnets[0]); SG=…`; `echo "inputs OK"` | 1 | 4 | 0 | 0 | |
| 8 | 13:30:20 | 2 Node On-Demand | user data: `describe-cluster` → `printf` → file; `grep` → "user data OK" | 1 | 4 | 0 | 0 | |
| 9 | 13:30:27 | 2 Node On-Demand | `aws ec2 run-instances` m5.large (tags RunId, role=baseline) | 1 | 2 | 0 | 0 | InsufficientInstanceCapacity m5.large in the subnet's AZ (us-east-1a); no instance created |
| 10 | 13:30:36 | 3 Node join | `until kubectl get nodes -l role=baseline …` 900 s; `kubectl wait` | 1 | 3 | 0 | 900 | NO NODE after 900 s (the instance was never created; step 3 run after the step 2 error) |
| 11 | 13:49:31 | 2 Node On-Demand (retry) | `SUB=…` re-picked with `availability-zone=us-east-1b` (owner decision 13:49Z); `echo "subnet 1b OK"` | 1 | 2 | 0 | 0 | remedial: retry 1 of 1 after the capacity error (runbook §2 allows one retry) |
| 12 | 13:49:37 | 2 Node On-Demand (retry) | user data again (`describe-cluster` → `printf` → file; `grep`) | 1 | 4 | 0 | 0 | remedial: the file was removed by row 9 |
| 13 | 13:49:51 | 2 Node On-Demand (retry) | `aws ec2 run-instances` m5.large → instance created 13:49:54Z | 1 | 2 | 0 | 0 | remedial |
| 14 | 13:49:55 | 3 Node join | `until kubectl get nodes …`; `kubectl wait … Ready` → Ready, taint batch, m5.large | 1 | 3 | 0 | 30 | |
| 15 | 13:50:41 | 3 Node join | `kubectl get sa batch-train`, `batch-submit` annotations → 1, 1 | 1 | 2 | 0 | 0 | |
| 16 | 13:51:49 | 4 Bucket/message/Job | `aws s3api create-bucket` && `put-bucket-tagging` → bucket OK | 1 | 2 | 0 | 0 | |
| 17 | 13:52:00 | 4 Bucket/message/Job | `kubectl apply` submit Job (heredoc) → created | 1 | 1 | 1 | 0 | |
| 18 | 13:52:09 | 4 Bucket/message/Job | `kubectl apply` train Job (heredoc); `echo job_created_utc` | 1 | 2 | 1 | 0 | |
| 19 | 13:52:15 | 4 Bucket/message/Job | `kubectl wait` job (first condition) → job OK (SuccessCriteriaMet) 13:57:23 | 1 | 4 | 0 | 308 | |
| 20 | 13:58:30 | 5 Kiểm kết quả | `list-objects-v2` markers → 5; `TRAINING_STARTED` LastModified | 1 | 2 | 0 | 0 | |
| 21 | 13:58:34 | 5 Kiểm kết quả | `list-objects-v2` ckpt → 11; `sqs get-queue-attributes` → 0 0 | 1 | 2 | 0 | 0 | |
| 22 | 13:59:37 | 6 Idle window | `IDLE0=…`; `while` loop 1,800 s (passive) | 1 | 1 | 0 | 1807 | |
| 23 | 14:30:44 | 7 Trả node | `kubectl drain -l role=baseline`; `aws ec2 terminate-instances` → shutting-down | 1 | 2 | 0 | 0 | |
| 24 | 14:30:55 | 7 Trả node (T1) | `aws ec2 wait instance-terminated` && `kubectl delete node`; `T1=…; echo` | 1 | 4 | 0 | 36 | |
| 25 | 14:31:41 | 7 Inventory | `describe-instances` + `describe-volumes` by RunId → 0 0 | 1 | 3 | 0 | 0 | |
| 26 | 14:31:50 | 7 Dọn | `s3 rm --recursive` && `delete-bucket` && `delete job` ×2; `unset IID` | 1 | 5 | 0 | 0 | |
