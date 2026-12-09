# Phiếu đếm thao tác (EXPERIMENT_PLAN §5.1, §5.4; SPEC-P7 T4)

Dùng **cùng một luật** cho baseline thủ công và đường nền tảng (IDP). Mỗi run một bản sao; runner chép nó vào
`experiments/runs/<campaign>/<run>/interactions.md`. Claude ghi phiếu trong lúc bạn chạy; bạn chỉ chạy lệnh.

## Luật đếm (giống nhau cho hai đường)

| Loại | Đếm là | Ví dụ baseline | Ví dụ nền tảng |
|---|---|---|---|
| interaction | 1 mỗi lần người kích hoạt: gõ lệnh, submit form, approve hoặc merge, trả lời prompt, retry tay, sửa cấu hình | `aws ec2 run-instances`, `kubectl apply` | tạo PR, merge PR, retry bằng PR mới |
| command | 1 mỗi tiến trình CLI bạn gõ (một dòng có `&&` gồm hai lệnh thì đếm 2 command nhưng chỉ 1 interaction) | `create-bucket && put-bucket-tagging` = 2 | `git push` = 1 |
| automated action | thao tác do script hoặc controller làm thay | 8 thao tác của `bootstrap` (D8a) | kro, Crossplane, KEDA, Karpenter: mỗi object hoặc API call do controller tạo |
| wait | chờ thụ động; ghi thời gian, **không** đếm interaction | idle 1,800 s, chờ node Ready | chờ Argo sync, chờ Karpenter |
| error | mỗi lỗi nhìn thấy, kèm cách sửa (remedial action) | quota, timeout | Job Failed |

Không gom nhiều thao tác tự động thành "một bước" để có số đẹp. Báo cả ba số: interactions, commands và automated actions.

## Phiếu

Từ P8, `experiments/run_trial.sh baseline_manual` đọc phiếu này (SPEC-P8 P8-T4.1), nên phiếu có **dạng cố định**.
Chép mẫu dưới đây ra `~/zdr-p8-raw/<RUN_ID>/sheet-bl-<nnn>.md`, không để trong repo. Mỗi khoá một dòng `khoá: giá trị`, giờ
là UTC đầy đủ (`2026-12-09T11:02:03Z`). Runbook in sẵn đúng các dòng này, recorder chỉ chép lại. Runner chờ tới khi
`T1_utc` và `result` có giá trị rồi mới đọc. Bảng: mỗi hàng một bước, cột số đọc **từ phải sang**, nên ô hành động có dấu
`|` cũng không lệch số. Phiếu vào bundle nên **không ghi ID instance, IP, ARN hay endpoint**: có là bundle bị quarantine
(THREAT_MODEL T12).

Batch (`BASELINE_BATCH_MANUAL.md`):

```text
baseline_run_id: BL-BATCH-<UTC>
tenant: tenant-a
T0_utc:
node_ready_utc:
job_created_utc:
training_started_utc:
job_complete_utc:
idle_start_utc:
idle_end_utc:
T1_utc:
markers:
checkpoints:
queue_after:
inventory_after:
result:
```

RAG (`BASELINE_RAG_MANUAL.md`) dùng `baseline_run_id: BL-RAG-<UTC>`, `tenant`, `T0_utc`, `ready_utc`, `db_query_pass_utc`,
`T1_utc`, `inventory_after`, `result`. `result` là `PASS` hoặc `FAILED <lý do>`.

| # | UTC | Bước runbook | Lệnh / hành động (không ID, không ARN) | interactions | commands | automated actions | wait (s) | lỗi / cách sửa |
|---:|---|---|---|---:|---:|---:|---:|---|
| 1 | | | | | | | | |

Runner tính tổng từ bảng (không cần hàng **Tổng**), và kiểm stop rule §5.4 từ các mốc giờ:
- node Ready trong 3,600 s kể từ `T0_utc`;
- Job trong 2,700 s, từ `job_created_utc` tới `job_complete_utc`;
- idle ít nhất 1,800 s;
- teardown trong 1,800 s, từ `idle_end_utc` tới `T1_utc`;
- `markers: 5`, `checkpoints` ≥ 1, `queue_after: 0 0`, `inventory_after: 0 0`.

`T0_utc` sớm hơn preflight của runner thì run bị loại `OPERATOR_PROTOCOL_VIOLATION`: chỉ bắt đầu bước 1 sau khi runner in
`READY`.

## Kết quả cần chép vào evidence

- `cycle_time_seconds` = end − start, cộng thời gian dọn (từ preflight tới inventory sạch) để lập kế hoạch P9.
- `interactions`, `commands`, `automated_actions`, `wait_seconds`, `errors`.
- Cho batch: `billed_seconds` và `variable_compute_usd` từ `cost_calc.py` (đã tính, chưa đối soát, nên `PENDING` tới khi
  đọc Bills).
