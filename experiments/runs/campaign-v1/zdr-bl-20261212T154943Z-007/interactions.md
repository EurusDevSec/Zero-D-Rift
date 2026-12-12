# Phiếu baseline batch, window P9-L3-20261212-02, pair p7, n=7 (reserve pair, addendum A5 and A9) (BASELINE_INTERACTION_SHEET.md). Giờ UTC. CLOSED

baseline_run_id: BL-BATCH-20261212T155158Z
tenant: tenant-a
T0_utc: 2026-12-12T15:52:08Z
node_ready_utc: 2026-12-12T15:53:20Z
job_created_utc: 2026-12-12T15:54:17Z
training_started_utc: 2026-12-12T15:54:24Z
job_complete_utc: 2026-12-12T15:59:27Z
idle_start_utc: 2026-12-12T16:00:42Z
idle_end_utc: 2026-12-12T16:30:49Z
T1_utc: 2026-12-12T16:32:41Z
markers: 5
checkpoints: 11
queue_after: 0 0
inventory_after: 0 0
result: PASS

| # | UTC | Bước runbook | Lệnh / hành động (không ID, không ARN) | interactions | commands | automated actions | wait (s) | lỗi / cách sửa |
|---:|---|---|---|---:|---:|---:|---:|---|
| 1 | 15:51:44 | 0 Biến | `cd` && `export AWS_PROFILE AWS_REGION CL T=tenant-a` | 1 | 2 | 0 | 0 | |
| 2 | 15:51:47 | 0 Biến | `echo $T` → tenant-a (extra check by owner) | 1 | 1 | 0 | 0 | |
| 3 | 15:51:59 | 0 Biến | `RUN=…; REQ=…; BKT=…; echo` | 1 | 4 | 0 | 0 | |
| 4 | 15:52:06 | 0 Biến | `QURL=$(kubectl get cm batch-config …)`; `echo "queue OK"` | 1 | 2 | 0 | 0 | |
| 5 | 15:52:11 | 1 Preflight (T0) | `T0=…; echo`; `aws sts get-caller-identity` (masked) | 1 | 3 | 0 | 0 | |
| 6 | 15:52:21 | 1 Preflight | `kubectl get nodes -l pool=batch \| wc -l`; `kubectl get scaledjob -A \| wc -l` → 0, 0 | 1 | 2 | 0 | 0 | |
| 7 | 15:52:26 | 1 Preflight | `aws sqs get-queue-attributes` → 0 0 | 1 | 1 | 0 | 0 | |
| 8 | 15:52:39 | 2 Node On-Demand | `AMI=…; SUB=…(Subnets[0]); SG=…`; `echo "inputs OK"` | 1 | 4 | 0 | 0 | |
| 9 | 15:52:44 | 2 Node On-Demand | user data: `describe-cluster` → `printf` → file; `grep` → "user data OK" | 1 | 4 | 0 | 0 | |
| 10 | 15:52:50 | 2 Node On-Demand | `aws ec2 run-instances` m5.large (tags RunId, role=baseline) → instance created 15:52:49Z | 1 | 2 | 0 | 0 | |
| 11 | 15:53:26 | 3 Node join | `until kubectl get nodes …`; `kubectl wait … Ready` → Ready, taint batch, m5.large | 1 | 3 | 0 | 30 | |
| 12 | 15:53:39 | 3 Node join | `kubectl get sa …` pasted with a bracketed-paste prefix `[200~` → command not found; second half printed 0 | 1 | 2 | 0 | 0 | terminal paste artefact; nothing changed; rerun in row 14 |
| 13 | 15:53:40 | 3 Node join | stray `~` line → "Is a directory" | 1 | 1 | 0 | 0 | leftover of the same paste artefact; no effect |
| 14 | 15:53:48 | 3 Node join | `kubectl get sa batch-train`, `batch-submit` annotations → 1, 1 | 1 | 2 | 0 | 0 | remedial: rerun of row 12 |
| 15 | 15:53:57 | 4 Bucket/message/Job | `aws s3api create-bucket` && `put-bucket-tagging` → bucket OK | 1 | 2 | 0 | 0 | |
| 16 | 15:54:06 | 4 Bucket/message/Job | `kubectl apply` submit Job (heredoc) → created 15:54:06Z | 1 | 1 | 1 | 0 | |
| 17 | 15:54:18 | 4 Bucket/message/Job | `kubectl apply` train Job (heredoc); `echo job_created_utc` | 1 | 2 | 1 | 0 | |
| 18 | 15:59:34 | 4 Bucket/message/Job | `kubectl wait` job (first condition) → job OK (SuccessCriteriaMet) 15:59:27 | 1 | 4 | 0 | 313 | |
| 19 | 15:59:58 | 5 Kiểm kết quả | `list-objects-v2` markers → 5; `TRAINING_STARTED` LastModified | 1 | 2 | 0 | 0 | |
| 20 | 15:59:58+ | 5 Kiểm kết quả | `list-objects-v2` ckpt → 11; `sqs get-queue-attributes` → 0 0 | 1 | 2 | 0 | 0 | time: no prompt in the paste |
| 21 | 16:30:49 | 6 Idle window | `IDLE0=…`; `while` loop 1,800 s (passive) | 1 | 1 | 0 | 1807 | time = idle_end (no prompt in the paste) |
| 22 | 16:32:03 | 7 Trả node | `kubectl drain -l role=baseline`; `aws ec2 terminate-instances` → shutting-down | 1 | 2 | 0 | 0 | MFA refreshed by owner after idle_end, before step 7 (cue followed) |
| 23 | 16:32:42 | 7 Trả node (T1) | `aws ec2 wait instance-terminated` && `kubectl delete node`; `T1=…; echo` | 1 | 4 | 0 | 36 | |
| 24 | 16:32:48 | 7 Inventory | `describe-instances` + `describe-volumes` by RunId → 0 0 | 1 | 3 | 0 | 0 | |
| 25 | 16:32:48+ | 7 Dọn | `s3 rm --recursive` && `delete-bucket` && `delete job` ×2; `unset IID` | 1 | 5 | 0 | 0 | both jobs deleted; bucket head 404, jobs 0 0, baseline nodes 0 checked by Claude at 16:33:22 |
