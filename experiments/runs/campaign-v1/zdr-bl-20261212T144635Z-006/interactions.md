# Phiếu baseline batch, window P9-L3-20261212-02, pair p6, n=6 (reserve pair, addendum A5 and A9) (BASELINE_INTERACTION_SHEET.md). Giờ UTC. CLOSED

baseline_run_id: BL-BATCH-20261212T150317Z
tenant: tenant-b
T0_utc: 2026-12-12T15:03:42Z
node_ready_utc: 2026-12-12T15:04:59Z
job_created_utc: 2026-12-12T15:05:45Z
training_started_utc: 2026-12-12T15:05:52Z
job_complete_utc: 2026-12-12T15:10:55Z
idle_start_utc: 2026-12-12T15:14:38Z
idle_end_utc: 2026-12-12T15:44:44Z
T1_utc: 2026-12-12T15:46:49Z
markers: 5
checkpoints: 11
queue_after: 0 0
inventory_after: 0 0
result: PASS

| # | UTC | Bước runbook | Lệnh / hành động (không ID, không ARN) | interactions | commands | automated actions | wait (s) | lỗi / cách sửa |
|---:|---|---|---|---:|---:|---:|---:|---|
| 1 | 15:02:48 | 0 Biến | `cd` && `export AWS_PROFILE AWS_REGION CL T=tenant-a` | 1 | 2 | 0 | 0 | wrong tenant (sheet says tenant-b); corrected in row 3 before anything was created |
| 2 | 15:03:01 | 0 Biến | `RUN=…; REQ=…; BKT=…; echo` typed, cancelled with Ctrl+C before it ran | 1 | 0 | 0 | 0 | remedial: aborted line, nothing ran |
| 3 | 15:03:10 | 0 Biến | `cd` && `export AWS_PROFILE AWS_REGION CL T=tenant-b` | 1 | 2 | 0 | 0 | remedial: correct tenant |
| 4 | 15:03:13 | 0 Biến | `echo $T` → tenant-b (extra check by owner) | 1 | 1 | 0 | 0 | |
| 5 | 15:03:18 | 0 Biến | `RUN=…; REQ=…; BKT=…; echo` | 1 | 4 | 0 | 0 | |
| 6 | 15:03:39 | 0 Biến | `QURL=$(kubectl get cm batch-config …)`; `echo "queue OK"` | 1 | 2 | 0 | 0 | |
| 7 | 15:03:44 | 1 Preflight (T0) | `T0=…; echo`; `aws sts get-caller-identity` (masked) | 1 | 3 | 0 | 0 | |
| 8 | 15:03:53 | 1 Preflight | `kubectl get nodes -l pool=batch \| wc -l`; `kubectl get scaledjob -A \| wc -l` → 0, 0 | 1 | 2 | 0 | 0 | |
| 9 | 15:04:04 | 1 Preflight | `aws sqs get-queue-attributes` → 0 0 | 1 | 1 | 0 | 0 | |
| 10 | 15:04:16 | 2 Node On-Demand | `AMI=…; SUB=…(Subnets[0]); SG=…`; `echo "inputs OK"` | 1 | 4 | 0 | 0 | |
| 11 | 15:04:22 | 2 Node On-Demand | user data: `describe-cluster` → `printf` → file; `grep` → "user data OK" | 1 | 4 | 0 | 0 | |
| 12 | 15:04:29 | 2 Node On-Demand | `aws ec2 run-instances` m5.large (tags RunId, role=baseline) → instance created 15:04:28Z | 1 | 2 | 0 | 0 | |
| 13 | 15:05:05 | 3 Node join | `until kubectl get nodes …`; `kubectl wait … Ready` → Ready, taint batch, m5.large | 1 | 3 | 0 | 30 | |
| 14 | 15:05:14 | 3 Node join | `kubectl get sa batch-train`, `batch-submit` annotations → 1, 1 | 1 | 2 | 0 | 0 | |
| 15 | 15:05:25 | 4 Bucket/message/Job | `aws s3api create-bucket` && `put-bucket-tagging` → bucket OK | 1 | 2 | 0 | 0 | |
| 16 | 15:05:36 | 4 Bucket/message/Job | `kubectl apply` submit Job (heredoc) → created 15:05:36Z | 1 | 1 | 1 | 0 | |
| 17 | 15:05:46 | 4 Bucket/message/Job | `kubectl apply` train Job (heredoc); `echo job_created_utc` | 1 | 2 | 1 | 0 | |
| 18 | 15:11:02 | 4 Bucket/message/Job | `kubectl wait` job (first condition) → job OK (SuccessCriteriaMet) 15:10:55 | 1 | 4 | 0 | 313 | |
| 19 | 15:11:24 | 5 Kiểm kết quả | `list-objects-v2` markers → 5; `TRAINING_STARTED` LastModified | 1 | 2 | 0 | 0 | |
| 20 | 15:11:24+ | 5 Kiểm kết quả | `list-objects-v2` ckpt → 11; `sqs get-queue-attributes` → 0 0 | 1 | 2 | 0 | 0 | time: no prompt in the paste |
| 21 | 15:44:44 | 6 Idle window | `IDLE0=…`; `while` loop 1,800 s (passive) | 1 | 1 | 0 | 1806 | time = idle_end (no prompt in the paste) |
| 22 | 15:46:11 | 7 Trả node | `kubectl drain -l role=baseline`; `aws ec2 terminate-instances` → shutting-down | 1 | 2 | 0 | 0 | MFA refreshed by owner after idle_end, before step 7 (cue followed) |
| 23 | 15:46:50 | 7 Trả node (T1) | `aws ec2 wait instance-terminated` && `kubectl delete node`; `T1=…; echo` | 1 | 4 | 0 | 36 | |
| 24 | 15:47:02 | 7 Inventory | `describe-instances` + `describe-volumes` by RunId → 0 0 | 1 | 3 | 0 | 0 | |
| 25 | 15:47:02+ | 7 Dọn | `s3 rm --recursive` && `delete-bucket` && `delete job` ×2; `unset IID` | 1 | 5 | 0 | 0 | both jobs deleted; bucket head 404, jobs 0 0, baseline nodes 0 checked by Claude at 15:48:06 |
