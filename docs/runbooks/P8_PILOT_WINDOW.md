# P8: window pilot (P8-T4.2, DRF-99)

> **TL;DR**
> - **Để làm gì:** chạy thử toàn bộ bộ thí nghiệm một lần trên EKS, tất cả `official=false`, để đo thời gian mỗi loại trial
>   và sửa lỗi harness **trước** khi freeze. Số liệu pilot không bao giờ vào kết quả chính thức.
> - **Đích đạt:** mỗi runner chạy ít nhất một lần, có bảng cycle time quan sát được, dọn xong ra `CLEAN`.
> - **Trạng thái:** đơn nháp, chờ 3 việc ở mục 2 rồi bạn duyệt.
> - **Liên quan:** SPEC-P8 P8-T4.2, D12, D14 (hoãn 08/12), D17; EXPERIMENT_PLAN 0.3.0; `P8_SG_DRIFT.md` (dựng cluster
>   và lab); `P8_RDS_RECOVERY.md`; `P8_WINDOW_TEARDOWN.md` (dọn); `.agent/memory/cold_memory.md` "Window operations".

Ví von: pilot là **buổi tổng duyệt trước đêm diễn**. Diễn đủ mọi tiết mục một lần, bấm giờ từng tiết mục và sửa chỗ vấp.
Khán giả chưa vào, nên không tiết mục nào được tính điểm.

## 1. Đơn xin duyệt

Không ghi account ID, ARN, IP, ID tài nguyên hay endpoint vào đây, vào chat hay vào Linear.

```
WINDOW REQUEST — P8 pilot
RunId:             P8-L3-<ngày>-01                         ← theo ngày chạy
Bắt đầu:           <ngày> HH:MM Asia/Saigon = HH−7:MM Z     ← bạn chọn, lúc weekly usage của Claude còn nhiều
Kết thúc cứng:     bắt đầu + 5 giờ; tag ExpiresAt = giờ này (UTC ...Z)
Freeze-new-create: kết thúc cứng − 1,5 giờ (sau giờ này không bắt đầu trial mới, chỉ dọn)
Nhắc dọn:          Claude nhắc lúc kết thúc cứng − 1 giờ; quá giờ là chạy down.sh, không gia hạn
Teardown owner:    HoangLV, có mặt suốt window. Nếu Claude hết usage giữa chừng: bạn tự chạy
                   `bash infra/p8-window/down.sh` theo P8_WINDOW_TEARDOWN.md
Người chạy:        Claude (dựng, trial, đo, dọn). Bạn: làm mới MFA, gõ tay arm baseline H5, gõ 2 xác nhận của H6
Git revision:      main sau khi merge PR #133; ghi SHA ở cổng; không sửa code trong window
                   (lỗi harness: ghi lại, sửa sau window, theo P8-T4.2)
Plan:              full.tfplan như window 07/12 (base 96 + drift lab 4 + recovery lab 10 = 110), plan_assert PASS
IAM:               role Terraform vẫn là AdministratorAccess (D14 hoãn, owner 08/12). Không đổi IAM trong window
Bộ pilot (D12):    suite ×1, H1 ×2, H2 ×2, một cặp H5, H4 ×3 (M3), H6 ×1; tất cả official=false, WARMUP_NOT_OFFICIAL
Ước tính:          ≈ 0,5 USD/giờ × 5 giờ ≈ 2,5 USD; cộng node Spot H2, node baseline H5, restore H6 ≈ 0,2 USD → ≈ 2,7 USD
Trần window:       3,5 USD gross, gồm mọi lần thử lại
P8 đã tiêu:        ≈ 3,0–4,4 USD (window 07/12 ≈ 2,0–2,4; phần việc dự định của 05/12 ≈ 1–2). Trần P8 (D16) 8 USD,
                   nên còn ≈ 3,6–5,0. Phần quên dọn 05–07/12 tính riêng, ngoài trần P8
Envelope 100 USD:  còn khoảng 78 USD (Bills 08/12: tháng 12 = 19,02; trước 27/11 = 2,39). Đọc lại Bills ở cổng
Owner duyệt:       "Duyệt window P8-L3-<ngày>-01, trần 3,5 USD" (gõ trong chat)
```

## 2. Việc trước window (không AWS)

| # | Việc | Ai | Xong khi |
|---|---|---|---|
| 1 | Review PR #133 (harness T4.1) bằng một session Claude riêng: diff cộng AC của SPEC P8-T4.1, `/code-review medium 133` | session review | các lỗi tìm được đã sửa hoặc bạn chấp nhận |
| 2 | Bỏ draft PR #133, bạn merge. Test ở commit main: `pytest -q tests/experiments`, `drift_scripts_offline.sh`, `infra/p8-window/tests/down_offline.sh`, `gitops/check.sh` | Claude, bạn merge | **Xong 08/12**: merge `6593c6d`, tất cả PASS ở main |
| 2b | **Lấp gap T4.1 làm thiếu dữ liệu thu trong window** (owner chọn 08/12: "Chỉ phần ảnh hưởng window"): manifest đủ mọi trường §8, quét secret bằng marker giả (THREAT_MODEL T12), preflight trạng thái §4.2. Mỗi phần có test offline chạy thẳng `run_trial.sh` (`tests/experiments/run_trial_offline.sh`) | Claude, bạn merge | test PASS, PR đã merge |
| 2c | **Để sau pilot, trước freeze (P8-T4.3)**: chart của analysis, runner `h5_pair` và `baseline_manual`. Pilot không cần chúng: chart vẽ từ dữ liệu đã thu, còn arm baseline của H5 gõ tay theo mục 3 | ghi nhận | không chặn pilot |
| 3 | **Arm baseline của cặp H5:** `run_trial.sh` chưa có runner `baseline_manual` (SPEC P8-T4.1). Pilot chạy arm này theo cách P7 (bạn gõ, Claude ghi vào sheet). Ghi thành finding; runner `baseline_manual` là việc phải xong trước freeze (P8-T4.3) | Claude | **Đã đồng ý 08/12**, owner nguyên văn: "Gõ tay kiểu P7" |
| 4 | PR #132 (bật `smoke-1` cho cảnh 4 của demo): đóng PR này nếu H2 #1 đã đủ để quay cảnh 4, vì `run_trial.sh h2` tự push request | bạn quyết | trước cổng |

## 3. Thứ tự trong window

Mỗi trial: `CAMPAIGN=pilot-p8 WARMUP=1 POSITION=<số thứ tự> experiments/run_trial.sh <exp> <n> [...]`, không có `OFFICIAL=1`.
Các trial được xếp sẵn thành một script chạy nối tiếp **trước** mỗi lần làm mới MFA (bài học 07/12: mất 30 phút vì chưa xếp).

| # | Việc | Ước (phút) |
|---|---|---|
| 0 | Cổng T−30, chỉ đọc: `inventory.sh` CLEAN, `check.sh` PASS, plan 110 và `plan_assert.sh` PASS, cập nhật allowlist IP trong `run.tfvars` | 15 |
| 1 | Dựng base, platform config (`P8_SG_DRIFT.md` B–C), rồi apply 2 lab | 45 |
| 2 | Suite ×1 ở commit pilot | 10 |
| 3 | H1 #1 tenant-a, H1 #2 tenant-b | 20 |
| 4 | H2 #1 tenant-a (quay cảnh 4), H2 #2 tenant-b với `PAIR=1` (arm tối ưu của cặp H5, chạy trên Spot) | 30 |
| 5 | Arm baseline của cặp H5: bạn gõ tay theo cách P7 | 25 |
| 6 | H4 ×3, mutation M3 | 20 |
| 7 | H6 ×1, trong terminal của bạn (2 câu xác nhận) | 25 |
| 8 | Bảng cycle time (đo thật từ `t0` tới end, cleanup, inventory) | 10 |
| 9 | `bash infra/p8-window/down.sh`, rồi `RESULT: CLEAN` | 30 |

Tổng ước khoảng 3,9 giờ, trong window 5 giờ. Nếu tới freeze-new-create mà còn trial chưa chạy: bỏ trial đó, ghi lại, rồi dọn.

`run_trial.sh` dừng trước `t0` khi trạng thái §4.2 sai: lỗi ghi `preflight (§4.2): state ... not met: <check>=FAIL...`, run được giữ với mã `SAFETY_ABORT_BEFORE_T0`. Sửa đúng check đó (ví dụ request cũ còn trên main, queue chưa trống) rồi chạy trial kế tiếp với số mới, không chạy lại số cũ.
Thoát mã 3 nghĩa là bundle có dạng identifier hoặc secret (T12): file đã chuyển sang `~/zdr-p8-raw/<RUN_ID>/<run_id>/quarantined-bundle/`, trong repo chỉ còn `QUARANTINED.json` (chỉ có loại và tên file). Không commit thư mục đó. Ghi run vào evidence bằng tay, rồi chạy tiếp.

**Sửa sau pilot 09/12** (evidence `P8-T4.2_PILOT_20261209.md`, F1–F5):
- Suite: chạy pha control với `RUN_ID=<window>-suite-control`, rồi đưa đúng file đó cho `run_trial.sh suite N <file>`.
  Runner lấy `RUN_ID` của suite từ file control, và từ chối (trước `t0`) file control của window khác.
- H1, H2: trial hỏng trước lúc push không còn để lại file request; trial sau tự bỏ file chưa push đó.
- Bộ quét T12 bỏ qua đúng địa chỉ IMDS cố định; mọi IPv4 khác vẫn bị quarantine.
- H4: xem `end_bracket_s` và `poll_call_max_s` trong `P8_SG_DRIFT.md` S2.
- Script hàng đợi của window xếp arm baseline H5 ngay sau suite (bài học xếp lịch trong `.agent/memory/cold_memory.md`).

## 4. Sau window

| Khi | Việc | Ai |
|---|---|---|
| ngay | Evidence `docs/evidence/p8/P8-T4.2_PILOT_<ngày>.md`: bảng cycle time, lỗi harness và cách sửa, chi phí ước | Claude |
| ngay | Sửa lỗi harness trên branch mới; không đổi target, timeout hay luật (P8-T4.2) | Claude |
| ngày hôm sau | Inventory trễ `down.sh 8 8`; đọc Bills | Claude chạy, bạn đọc Bills |
| sau đó | P8-T4.3: preconditions, kế hoạch P9 từ bảng cycle time, freeze, tag `campaign-v1` | Claude soạn, bạn duyệt |

## 4b. Window bổ sung P8-L3-20261209-02: arm baseline H5 (owner 09/12 chọn "Window -02 hôm nay")

Pilot 09/12 (-01) bỏ arm baseline vì luật freeze-new-create, nên cặp `pilot-1` còn INCOMPLETE. Window này chỉ chạy arm đó,
bằng runner `baseline_manual` mới, để đóng ô pilot của P8-T4.2 trước freeze.

```
WINDOW REQUEST — P8 pilot, arm baseline H5
RunId:             P8-L3-20261209-02
Kết thúc cứng:     bắt đầu + 3 giờ; freeze-new-create: bắt đầu + 2 giờ; nhắc dọn: kết thúc cứng − 45 phút
Git revision:      main sau khi merge PR runner H5 (h5_pair, baseline_manual, chart); ghi SHA ở cổng
Plan:              chỉ base (96), không bật drift lab và recovery lab; plan_assert PASS
IAM:               role Terraform vẫn rộng (D14 hoãn); không đổi IAM
Việc:              một arm baseline: `run_trial.sh baseline_manual 1 batch <phiếu> pilot-1`, WARMUP=1, không OFFICIAL.
                   Bạn gõ BASELINE_BATCH_MANUAL.md (tenant-a), Claude ghi phiếu
Ước tính:          base ≈ 0,5 USD/giờ × ≈ 2,5 giờ ≈ 1,25 USD; node m5.large On-Demand ≈ 1 giờ ≈ 0,1 USD → ≈ 1,35 USD
Trần window:       1,5 USD gross
P8 đã tiêu:        ≈ 4,9–6,3 USD (evidence pilot 09/12) → sau window ≈ 6,3–7,7, dưới trần P8 8 USD
Teardown owner:    HoangLV; `bash infra/p8-window/down.sh`, rồi `RESULT: CLEAN` trong cùng session
Owner duyệt:       "Duyệt window P8-L3-20261209-02, trần 1,5 USD" (gõ trong chat)
```

| # | Việc | Ước (phút) |
|---|---|---|
| 0 | Cổng: `inventory.sh` CLEAN, `check.sh` PASS, IP trong `run.tfvars`, plan base 96 và `plan_assert.sh` PASS | 15 |
| 1 | Apply base; `up.sh` bước 1–5 (Argo CD, annotate, platform-config, `batch-config`, purge) | 30 |
| 2 | Runner `baseline_manual` in `READY`; bạn gõ bước 0–7 của `BASELINE_BATCH_MANUAL.md` | 75 |
| 3 | Runner đọc phiếu, cost của arm (§15.2) ngay sau terminate | 5 |
| 4 | `down.sh`, `RESULT: CLEAN` | 25 |

Pair `pilot-1`: arm optimized là `zdr-h2-20261209T070659Z-002` (window -01), arm baseline ở window này. Hai arm khác
window: §15.6 muốn cùng window "khi khả thi". Với pilot (không tính), đây là độ lệch được ghi lại, không phải luật mới.

## 5. Hoàn tác

Window đã dựng thì dọn bằng `P8_WINDOW_TEARDOWN.md`. Đơn này chỉ là tài liệu: bỏ đơn thì revert commit thêm file này.
