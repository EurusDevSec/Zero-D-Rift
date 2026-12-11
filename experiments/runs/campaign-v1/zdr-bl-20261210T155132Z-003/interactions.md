# Phiếu baseline batch, window P9-L3-20261210-02, pair p3, n=3 (BASELINE_INTERACTION_SHEET.md). Giờ UTC.

baseline_run_id: BL-BATCH-20261210T155424Z
tenant: tenant-a
T0_utc: 2026-12-10T15:54:37Z
node_ready_utc: 2026-12-10T15:56:45Z
job_created_utc: 2026-12-10T15:57:56Z
training_started_utc: 2026-12-10T15:58:03Z
job_complete_utc: 2026-12-10T16:03:06Z
idle_start_utc: 2026-12-10T16:04:21Z
idle_end_utc: 2026-12-10T16:34:27Z
T1_utc: 2026-12-10T16:36:07Z
markers: 5
checkpoints: 11
queue_after: 0 0
inventory_after: 0 0
result: PASS

| # | UTC | Bước runbook | Lệnh / hành động (không ID, không ARN) | interactions | commands | automated actions | wait (s) | lỗi / cách sửa |
|---:|---|---|---|---:|---:|---:|---:|---|
| 1 | 15:54:19 | 0 Biến | `cd` && `export AWS_PROFILE AWS_REGION CL T=tenant-a` | 1 | 2 | 0 | 0 | |
| 2 | 15:54:24 | 0 Biến | `RUN=…; REQ=…; BKT=…; echo` | 1 | 4 | 0 | 0 | |
| 3 | 15:54:31 | 0 Biến | `QURL=$(kubectl get cm batch-config …)`; `echo "queue OK"` | 1 | 2 | 0 | 0 | |
| 4 | 15:54:37 | 1 Preflight (T0) | `T0=…; echo`; `aws sts get-caller-identity` (masked) | 1 | 3 | 0 | 0 | |
| 5 | 15:54:44 | 1 Preflight | `kubectl get nodes -l pool=batch \| wc -l`; `kubectl get scaledjob -A \| wc -l` → 0, 0 | 1 | 2 | 0 | 0 | |
| 6 | 15:54:54 | 1 Preflight | `aws sqs get-queue-attributes` → 0 0 | 1 | 1 | 0 | 0 | |
| 7 | 15:55:06 | 2 Node On-Demand | `AMI=…; SUB=…(Subnets[0]); SG=…`; `echo "inputs OK"` | 1 | 4 | 0 | 0 | |
| 8 | 15:55:48 | 2 Node On-Demand | user data: `describe-cluster` → `printf` → file; `grep` → "user data OK" | 1 | 4 | 0 | 0 | |
| 9 | 15:55:54 | 2 Node On-Demand | `aws ec2 run-instances` m5.large → instance created 15:55:57Z | 1 | 2 | 0 | 0 | |
| 10 | 15:56:08 | 3 Node join | `until kubectl get nodes …`; `kubectl wait … Ready` → Ready, taint batch, m5.large | 1 | 3 | 0 | 43 | |
| 11 | 15:56:55 | 3 Node join | `kubectl get sa batch-train`, `batch-submit` annotations → 1, 1 | 1 | 2 | 0 | 0 | |
| 12 | 15:57:31 | 4 Bucket/message/Job | `aws s3api create-bucket` && `put-bucket-tagging` → bucket OK | 1 | 2 | 0 | 0 | |
| 13 | 15:57:40 | 4 Bucket/message/Job | `kubectl apply` submit Job (heredoc) → created 15:57:44Z | 1 | 1 | 1 | 0 | |
| 14 | 15:57:50 | 4 Bucket/message/Job | `kubectl apply` train Job (heredoc); `echo job_created_utc` | 1 | 2 | 1 | 0 | |
| 15 | 15:57:58 | 4 Bucket/message/Job | `kubectl wait` job (first condition) → job OK (SuccessCriteriaMet) 16:03:09 | 1 | 4 | 0 | 311 | |
| 16 | 16:04:07 | 5 Kiểm kết quả | `list-objects-v2` markers → 5; `TRAINING_STARTED` LastModified | 1 | 2 | 0 | 0 | |
| 17 | 16:04:14 | 5 Kiểm kết quả | `list-objects-v2` ckpt → 11; `sqs get-queue-attributes` → 0 0 | 1 | 2 | 0 | 0 | |
| 18 | 16:04:21 | 6 Idle window | `IDLE0=…`; `while` loop 1,800 s (passive) | 1 | 1 | 0 | 1806 | |
| 19 | 16:35:21 | 7 Trả node | `kubectl drain -l role=baseline`; `aws ec2 terminate-instances` → shutting-down | 1 | 2 | 0 | 0 | |
| 20 | 16:35:31 | 7 Trả node (T1) | `aws ec2 wait instance-terminated` && `kubectl delete node`; `T1=…; echo` | 1 | 4 | 0 | 36 | |
| 21 | 16:36:09 | 7 Inventory | `describe-instances` + `describe-volumes` by RunId → 0 0 | 1 | 3 | 0 | 0 | |
| 22 | 16:36:16 | 7 Dọn | `s3 rm --recursive` && `delete-bucket` && `delete job` ×2; `unset IID` | 2 | 5 | 0 | 0 | CLI hỏi mã MFA giữa lệnh (phiên còn < 15 phút nên CLI tự làm mới); owner nhập mã, chuỗi lệnh chạy tiếp; bucket đã xoá (head-bucket 404) |
