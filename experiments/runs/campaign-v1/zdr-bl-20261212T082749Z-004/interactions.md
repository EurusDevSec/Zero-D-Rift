# Phiếu baseline batch, window P9-L3-20261212-01, pair p4, n=4 (BASELINE_INTERACTION_SHEET.md). Giờ UTC.

baseline_run_id: BL-BATCH-20261212T074510Z
tenant: tenant-a
T0_utc: 2026-12-12T07:45:26Z
node_ready_utc: 2026-12-12T07:47:18Z
job_created_utc: 2026-12-12T07:48:02Z
training_started_utc: 2026-12-12T07:48:08Z
job_complete_utc: 2026-12-12T07:53:11Z
idle_start_utc: 2026-12-12T07:53:47Z
idle_end_utc: 2026-12-12T08:23:52Z
T1_utc: 2026-12-12T08:24:50Z
markers: 5
checkpoints: 11
queue_after: 0 0
inventory_after: 0 0
result: PASS

| # | UTC | Bước runbook | Lệnh / hành động (không ID, không ARN) | interactions | commands | automated actions | wait (s) | lỗi / cách sửa |
|---:|---|---|---|---:|---:|---:|---:|---|
| 1 | 07:45:07 | 0 Biến | `cd` && `export AWS_PROFILE AWS_REGION CL T=tenant-a` | 1 | 2 | 0 | 0 | |
| 2 | 07:45:11 | 0 Biến | `RUN=…; REQ=…; BKT=…; echo` | 1 | 4 | 0 | 0 | |
| 3 | 07:45:23 | 0 Biến | `QURL=$(kubectl get cm batch-config …)`; `echo "queue OK"` | 1 | 2 | 0 | 0 | |
| 4 | 07:45:29 | 1 Preflight (T0) | `T0=…; echo`; `aws sts get-caller-identity` (masked) | 1 | 3 | 0 | 0 | |
| 5 | 07:45:38 | 1 Preflight | `kubectl get nodes -l pool=batch \| wc -l`; `kubectl get scaledjob -A \| wc -l` → 0, 0 | 1 | 2 | 0 | 0 | |
| 6 | 07:45:44 | 1 Preflight | `aws sqs get-queue-attributes` → 0 0 | 1 | 1 | 0 | 0 | |
| 7 | 07:46:27 | 2 Node On-Demand | `AMI=…; SUB=…(Subnets[0]); SG=…`; `echo "inputs OK"` | 1 | 4 | 0 | 0 | |
| 8 | 07:46:36 | 2 Node On-Demand | user data: `describe-cluster` → `printf` → file; `grep` → "user data OK" | 1 | 4 | 0 | 0 | |
| 9 | 07:46:48 | 2 Node On-Demand | `aws ec2 run-instances` m5.large → instance created 07:46:47Z | 1 | 2 | 0 | 0 | |
| 10 | 07:47:25 | 3 Node join | `until kubectl get nodes …`; `kubectl wait … Ready` → Ready, taint batch, m5.large | 1 | 3 | 0 | 31 | |
| 11 | 07:47:34 | 3 Node join | `kubectl get sa batch-train`, `batch-submit` annotations → 1, 1 | 1 | 2 | 0 | 0 | |
| 12 | 07:47:43 | 4 Bucket/message/Job | `aws s3api create-bucket` && `put-bucket-tagging` → bucket OK | 1 | 2 | 0 | 0 | |
| 13 | 07:47:53 | 4 Bucket/message/Job | `kubectl apply` submit Job (heredoc) → created 07:47:53Z | 1 | 1 | 1 | 0 | |
| 14 | 07:48:02 | 4 Bucket/message/Job | `kubectl apply` train Job (heredoc); `echo job_created_utc` | 1 | 2 | 1 | 0 | |
| 15 | 07:53:18 | 4 Bucket/message/Job | `kubectl wait` job (first condition) → job OK (SuccessCriteriaMet) 07:53:15 | 1 | 4 | 0 | 313 | |
| 16 | 07:53:26 | 5 Kiểm kết quả | `list-objects-v2` markers → 5; `TRAINING_STARTED` LastModified | 1 | 2 | 0 | 0 | |
| 17 | 07:53:33 | 5 Kiểm kết quả | `list-objects-v2` ckpt → 11; `sqs get-queue-attributes` → 0 0 | 1 | 2 | 0 | 0 | |
| 18 | 08:23:53 | 6 Idle window | `IDLE0=…`; `while` loop 1,800 s (passive) | 1 | 1 | 0 | 1805 | |
| 19 | 08:24:10 | 7 Trả node | `kubectl drain -l role=baseline`; `aws ec2 terminate-instances` → shutting-down | 1 | 2 | 0 | 0 | |
| 20 | 08:24:50 | 7 Trả node (T1) | `aws ec2 wait instance-terminated` && `kubectl delete node`; `T1=…; echo` | 1 | 4 | 0 | 36 | |
| 21 | 08:25:00 | 7 Inventory | `describe-instances` + `describe-volumes` by RunId → 0 0 | 1 | 3 | 0 | 0 | |
| 22 | 08:25:00+ | 7 Dọn | `s3 rm --recursive` && `delete-bucket` && `delete job` ×2; `unset IID` | 1 | 5 | 0 | 0 | MFA not refreshed before step 7 (cue skipped); session had about 19 min left, no prompt. Bucket head 404 at 08:25:40 |
