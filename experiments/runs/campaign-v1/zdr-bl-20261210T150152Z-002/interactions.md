# Phiếu baseline batch, window P9-L3-20261210-02, pair p2, n=2 (BASELINE_INTERACTION_SHEET.md). Giờ UTC.

baseline_run_id: BL-BATCH-20261210T150410Z
tenant: tenant-b
T0_utc: 2026-12-10T15:04:40Z
node_ready_utc: 2026-12-10T15:06:56Z
job_created_utc: 2026-12-10T15:08:43Z
training_started_utc: 2026-12-10T15:08:51Z
job_complete_utc: 2026-12-10T15:13:53Z
idle_start_utc: 2026-12-10T15:16:05Z
idle_end_utc: 2026-12-10T15:46:11Z
T1_utc: 2026-12-10T15:48:03Z
markers: 5
checkpoints: 11
queue_after: 0 0
inventory_after: 0 0
result: PASS

| # | UTC | Bước runbook | Lệnh / hành động (không ID, không ARN) | interactions | commands | automated actions | wait (s) | lỗi / cách sửa |
|---:|---|---|---|---:|---:|---:|---:|---|
| 1 | 15:03:54 | 0 Biến | `cd` && `export AWS_PROFILE AWS_REGION CL T=tenant-b` | 1 | 2 | 0 | 0 | |
| 2 | 15:04:10 | 0 Biến | `RUN=…; REQ=…; BKT=…; echo` | 1 | 4 | 0 | 0 | |
| 3 | 15:04:30 | 0 Biến | `QURL=$(kubectl get cm batch-config …)`; `echo "queue OK"` | 1 | 2 | 0 | 0 | |
| 4 | 15:04:40 | 1 Preflight (T0) | `T0=…; echo`; `aws sts get-caller-identity` (masked) | 1 | 3 | 0 | 0 | |
| 5 | 15:04:48 | 1 Preflight | `kubectl get nodes -l pool=batch \| wc -l`; `kubectl get scaledjob -A \| wc -l` → 0, 0 | 1 | 2 | 0 | 0 | |
| 6 | 15:04:59 | 1 Preflight | `aws sqs get-queue-attributes` → 0 0 | 1 | 1 | 0 | 0 | |
| 7 | 15:05:56 | 2 Node On-Demand | `AMI=…; SUB=…(Subnets[0]); SG=…`; `echo "inputs OK"` | 1 | 4 | 0 | 0 | |
| 8 | 15:06:11 | 2 Node On-Demand | user data: `describe-cluster` → `printf` → file; `grep` → "user data OK" | 1 | 4 | 0 | 0 | |
| 9 | 15:06:17 | 2 Node On-Demand | `aws ec2 run-instances` m5.large → instance created 15:06:21Z | 1 | 2 | 0 | 0 | |
| 10 | 15:06:22 | 3 Node join | `until kubectl get nodes …`; `kubectl wait … Ready` → Ready, taint batch, m5.large | 1 | 3 | 0 | 35 | |
| 11 | 15:07:24 | 3 Node join | `kubectl get sa batch-train`, `batch-submit` annotations → 1, 1 | 1 | 2 | 0 | 0 | |
| 12 | 15:08:14 | 4 Bucket/message/Job | `aws s3api create-bucket` && `put-bucket-tagging` → bucket OK | 1 | 2 | 0 | 0 | |
| 13 | 15:08:26 | 4 Bucket/message/Job | `kubectl apply` submit Job (heredoc) → created 15:08:31Z | 1 | 1 | 1 | 0 | |
| 14 | 15:08:38 | 4 Bucket/message/Job | `kubectl apply` train Job (heredoc); `echo job_created_utc` | 1 | 2 | 1 | 0 | |
| 15 | 15:08:44 | 4 Bucket/message/Job | `kubectl wait` job (first condition) → job OK (SuccessCriteriaMet) 15:13:57 | 1 | 4 | 0 | 313 | |
| 16 | 15:15:43 | 5 Kiểm kết quả | `list-objects-v2` markers → 5; `TRAINING_STARTED` LastModified | 1 | 2 | 0 | 0 | |
| 17 | 15:15:52 | 5 Kiểm kết quả | `list-objects-v2` ckpt → 11; `sqs get-queue-attributes` → 0 0 | 1 | 2 | 0 | 0 | |
| 18 | 15:16:05 | 6 Idle window | `IDLE0=…`; `while` loop 1,800 s (passive) | 1 | 1 | 0 | 1806 | |
| 19 | 15:47:14 | 7 Trả node | `kubectl drain -l role=baseline`; `aws ec2 terminate-instances` → shutting-down | 1 | 2 | 0 | 0 | |
| 20 | 15:47:41 | 7 Trả node (T1) | `aws ec2 wait instance-terminated` && `kubectl delete node`; `T1=…; echo` | 1 | 4 | 0 | 22 | |
| 21 | 15:48:08 | 7 Inventory | `describe-instances` + `describe-volumes` by RunId → 0 0 | 1 | 3 | 0 | 0 | |
| 22 | 15:48:16 | 7 Dọn | `s3 rm --recursive` && `delete-bucket` && `delete job` ×2; `unset IID` | 1 | 5 | 0 | 0 | |
