# P9: window chiến dịch chính thức (P9-T1, DRF-102)

> **TL;DR**
> - **Để làm gì:** chạy các trial **chính thức** của `campaign-v1` (tag `campaign-v1.1`), mỗi window một lần dựng,
>   một lần dọn, `RESULT: CLEAN` trong cùng session.
> - **Đích đạt:** đủ số trial của từng window theo freeze §5, mọi bundle có hash, inventory CLEAN ngay và hôm sau.
> - **Trạng thái:** mục 1 là mẫu đơn; 1b là đơn P9-1 (đã chạy 10/12, evidence `P9-T2_WINDOW_20261210.md`); 1c là đơn
>   P9-2, chờ bạn duyệt. Từ P9-2, cổng đọc tag `campaign-v1.2` (addendum A7).
> - **Liên quan:** SPEC-P9 §5, §6, §10.2, D1–D16; freeze record `campaign-v1` và addendum A1–A6; EXPERIMENT_PLAN 0.3.0;
>   `P8_PILOT_WINDOW.md` (cách chạy pilot); `P8_WINDOW_TEARDOWN.md` (dọn); `.agent/memory/cold_memory.md` "Window operations".

Ví von: pilot là **buổi tổng duyệt**, còn P9 là **đêm diễn có chấm điểm**. Kịch bản đã đóng dấu (freeze), không ai được
sửa lời thoại giữa chừng. Diễn hỏng một cảnh thì cảnh đó vẫn được ghi điểm là hỏng, không được diễn lại cho đẹp.

Không ghi account ID, ARN, IP, endpoint, tên node, queue URL hay ID tài nguyên vào file này, vào chat hay vào Linear.

## 1. Mẫu đơn xin duyệt (mọi window P9)

```
WINDOW REQUEST — P9-<k> (<nội dung>)
RunId:             P9-L3-<YYYYMMDD>-<NN>
Bắt đầu:           <ngày> HH:MM Asia/Saigon = HH−7:MM Z
Kết thúc cứng:     bắt đầu + <elapsed + 1,5> giờ; tag ExpiresAt = giờ này (UTC ...Z)
Freeze-new-create: không bắt đầu trial nào nếu (phút dự kiến của trial + 40) vượt kết thúc cứng (SPEC-P9 §10.2)
Nhắc dọn:          Claude nhắc lúc kết thúc cứng − 1 giờ; quá giờ là chạy down.sh, không gia hạn
Teardown owner:    HoangLV, có mặt suốt window. Nếu Claude dừng giữa chừng: bạn tự chạy
                   `bash infra/p8-window/down.sh` theo P8_WINDOW_TEARDOWN.md
Người chạy:        Claude (cổng, dựng, queue, evidence, dọn). Bạn: làm mới MFA, gõ tay baseline, gõ xác nhận H6
Git revision:      origin/main sau khi merge PR SPEC-P9; ghi SHA ở cổng; KHÔNG sửa code trong window (D3)
Cổng freeze:       A5 diff so với campaign-v1.1 rỗng; git status tests/runbooks rỗng; git_dirty=false ở manifest đầu
Plan:              base 96 (P9-1/2/3/R) hoặc full 110 (P9-4); plan_assert PASS
IAM:               role Terraform vẫn rộng (D14 hoãn, giới hạn đã ghi). Không đổi IAM
Trial:             <danh sách theo freeze §5, kèm số N>
Ước tính:          <SPEC-P9 §10.2>
Trần window:       <ước tính + khoảng 30 %> USD gross, gồm mọi lần thử lại
P9 đã tiêu:        <tổng ước của các window P9 trước>; trần P9 (D10) 17 USD
Envelope 100 USD:  còn khoảng 76 USD trước P9 (Bills 10/12, A4)
Owner duyệt:       "Duyệt window P9-L3-<ngày>-<NN>, trần <x> USD" (gõ trong chat)
```

## 1b. Đơn P9-1 (RAG), chờ bạn duyệt

```
WINDOW REQUEST — P9-1 (RAG)
RunId:             P9-L3-20261210-01
Bắt đầu:           10/12 <HH:MM> Asia/Saigon do bạn chọn (đề xuất 14:30 = 07:30Z, sau khi PR SPEC-P9 đã merge)
Kết thúc cứng:     bắt đầu + 5,5 giờ (đề xuất 13:00Z = 20:00 Asia/Saigon); ExpiresAt = giờ này
Freeze-new-create: trial nào có (phút dự kiến + 40) vượt kết thúc cứng thì không bắt đầu.
                   Mốc riêng: nếu tới kết thúc cứng − 115 phút mà RAG gõ tay n=1 chưa bắt đầu, dừng queue và hỏi bạn
Nhắc dọn:          kết thúc cứng − 1 giờ
Teardown owner:    HoangLV; `bash infra/p8-window/down.sh`, rồi `RESULT: CLEAN` trong cùng session
Người chạy:        Claude: cổng, dựng, queue, evidence, dọn. Bạn: MFA, gõ tay 5 lần BASELINE_RAG_MANUAL.md
Git revision:      origin/main sau merge PR #145; SHA ghi ở cổng
Plan:              base 96, plan_assert PASS (ADMIN_WINDOW P4_WINDOW P5_WINDOW P6_WINDOW)
IAM:               role rộng (D14 hoãn); không đổi IAM
Trial (CAMPAIGN=campaign-v1):
  0  export_metrics.sh includeIdle=true, chỉ đọc, không phải trial (A3, đóng DRF-91)     ≈ 5 phút
  1  h1 901, WARMUP=1 (warm-up RAG, không tính)                                          ≈ 3
  2  suite: pha control rồi `suite 1 <file control>`, OFFICIAL=1                          ≈ 17
  3  h1 1 … h1 20, OFFICIAL=1 (lẻ tenant-a, chẵn tenant-b)                                ≈ 60
  4  baseline_manual 1 … 5 rag <phiếu>, OFFICIAL=1; bạn gõ, tenant-a                       ≈ 75
Ước tính:          3,9 giờ × ≈ 0,5 USD/giờ ≈ 1,9 USD (freeze §6; Bills 10/12 cho thấy hệ số này hơi cao)
Trần window:       2,5 USD gross
P9 đã tiêu:        0 (window đầu); trần P9 17 USD
Envelope 100 USD:  còn khoảng 76 USD (Bills 10/12)
Owner duyệt:       "Duyệt window P9-L3-20261210-01, trần 2,5 USD" (gõ trong chat)
```

## 1c. Đơn P9-2 (batch, cặp 1–3), chờ bạn duyệt

```
WINDOW REQUEST — P9-2 (batch, cặp 1–3)
RunId:             P9-L3-20261210-02
Trước cổng:        bạn merge PR A7 (sửa suite), rồi bảo Claude gắn tag campaign-v1.2 lên merge commit
Bắt đầu:           10/12 <HH:MM> Asia/Saigon do bạn chọn (đề xuất 19:45 = 12:45Z, sau khi có tag)
Kết thúc cứng:     bắt đầu + 7,5 giờ (đề xuất 20:15Z = 03:15 Asia/Saigon); ExpiresAt = giờ này
Freeze-new-create: trial nào có (phút dự kiến + 40) vượt kết thúc cứng thì không bắt đầu
Nhắc dọn:          kết thúc cứng − 1 giờ; dọn ngay sau trial cuối, rồi mới viết evidence
Teardown owner:    HoangLV; `bash infra/p8-window/down.sh`, rồi `RESULT: CLEAN` trong cùng session
Người chạy:        Claude: cổng, dựng, queue, evidence, dọn. Bạn: MFA, gõ tay 3 arm BASELINE_BATCH_MANUAL.md
Git revision:      origin/main có tag campaign-v1.2; SHA ghi ở cổng; KHÔNG sửa code trong window (D3)
Cổng freeze:       A5 diff so với campaign-v1.2 rỗng; git status tests/runbooks rỗng; run.tfvars đúng RunId và ExpiresAt
Plan:              base 96, plan_assert PASS (ADMIN_WINDOW P4_WINDOW P5_WINDOW P6_WINDOW)
IAM:               role rộng (D14 hoãn); không đổi IAM
Trial (CAMPAIGN=campaign-v1, q.sh của thư mục -02):
  1  pha control suite, rồi `suite 3 <file control>`, OFFICIAL=1 (chạy lại suite trên v1.2, A7)  ≈ 22 phút
  2  h2 902, WARMUP=1 (warm-up batch, không tính)                                                 ≈ 13
  3  cặp p1: baseline_manual 1 batch <phiếu-1> p1 (tenant-a) → h2 1 p1                            ≈ 63
  4  cặp p2: h2 2 p2 → baseline_manual 2 batch <phiếu-2> p2 (tenant-b)                            ≈ 63
  5  cặp p3: baseline_manual 3 batch <phiếu-3> p3 (tenant-a) → h2 3 p3                            ≈ 63
  6  h2 4 … h2 10, OFFICIAL=1 (chẵn tenant-b, lẻ tenant-a)                                         ≈ 91
Ước tính:          6,5 giờ × ≈ 0,5 USD/giờ + 3 arm baseline ≈ 3,5 USD (SPEC §10.2 là 6,1 giờ, 3,3 USD; cộng suite)
Trần window:       4,3 USD gross
P9 đã tiêu:        khoảng 1,6 USD (P9-1, ước); trần P9 17 USD
Envelope 100 USD:  còn khoảng 74 USD (76 trước P9, trừ P9-1 ước)
Owner duyệt:       "Duyệt window P9-L3-20261210-02, trần 4,3 USD" (gõ trong chat)
```

Luật riêng của P9-2:
- Mỗi arm baseline batch (50 phút) chỉ bắt đầu khi MFA còn ít nhất 3.300 s (`q.sh` tự chặn). Bạn làm mới MFA ngay sau
  30 phút giữ node (bước 6), trước bước 7 của `BASELINE_BATCH_MANUAL.md`.
- Arm của cặp p2 chạy ở `tenant-b`: ở bước 0 bạn gõ `T=tenant-b`.
- Trial H2 sau một arm chờ cost window của arm đó đóng (§15.5); runner tự kiểm.
- `q.sh` mới có 3 chặn lỗi: không cho pipe output (G1); tự đổi đường dẫn `/c/…` sang `C:/…` (G2); file phải tồn tại
  trước khi lấy vị trí (G3).

## 1d. Làm mới MFA (lệnh duy nhất đưa cho bạn)

Chỉ khi không lệnh nào đang chạy. Bước `rm` là bắt buộc: còn trên 15 phút thì AWS CLI dùng lại phiên cũ (P9-1, 09:31).

```bash
rm -f ~/.aws/cli/cache/*.json
aws sts get-caller-identity --profile zdr-bootstrap --query Arn --output text | sed -E 's/[0-9]{12}/<ACCOUNT>/'
```

## 2. Việc trước window (không AWS)

| # | Việc | Ai | Xong khi |
|---|---|---|---|
| 1 | Merge PR SPEC-P9 (#145, có file này) | bạn | `origin/main` có SPEC `APPROVED_20261210` |
| 2 | Chép script vận hành của pilot -01 sang `~/zdr-p8-raw/<RunId>/` (`gate-apply.sh` của -02, `up.sh` 7 bước, `q.sh`, `suite-control.sh`; P9-4 thêm `lab.sh`), đọc lại từng bước và bỏ bước nào tạo trạng thái ngoài freeze, đổi `RUN_ID`, `EXPIRES_AT`, `CAMPAIGN=campaign-v1`, bỏ `WARMUP=1` chung, thêm `OFFICIAL=1` cho trial chính thức; ghi `sha256sum` của từng file vào evidence (D15). Thư mục này nằm ngoài Git: runner và `down.sh` đã khoá đường dẫn `~/zdr-p8-raw` | Claude | hash có trong evidence |
| 3 | Ngân sách MFA của `q.sh` theo D13: `need = phút dự kiến × 60 + 900` (h1 3, suite 17, baseline rag 15, h2 13, h4 10, h6 18; baseline batch 50: chỉ chạy với MFA mới) | Claude | `q.sh` in đúng số |
| 4 | Dry run `q.sh` offline một lần, gọi thật mọi script ngoài (bài học `MSYS_NO_PATHCONV`) | Claude | không lỗi đường dẫn |
| 5 | `run.tfvars` ở bản checkout chính: `run_id`, `expires_at`, IP allowlist hiện tại của bạn (file bị gitignore, không commit) | Claude, bạn xác nhận IP | plan đọc đúng |
| 6 | Bạn chọn chỗ để bản sao thứ hai của `~/zdr-p8-raw/<RunId>/` (D5), chép ngay sau mỗi window | bạn | tên chỗ ghi trong evidence (không ghi đường dẫn có tên máy) |

## 3. Cổng T−30 (chỉ đọc, MFA vừa làm mới)

Chạy ở bản checkout chính, sau `git fetch`:

```bash
git fetch -q origin && git checkout -q main && git merge -q --ff-only origin/main && git rev-parse --short HEAD
git diff --stat campaign-v1.2 HEAD -- infra gitops ':!gitops/requests' workloads experiments ':!experiments/runs' \
  tests docs/experiments/EXPERIMENT_PLAN.md 'docs/runbooks/BASELINE_*'     # phải KHÔNG in gì (A5; P9-1 dùng v1.1)
git status --short -- tests docs/runbooks                                   # phải KHÔNG in gì (A5)
bash gitops/check.sh | tail -1                                              # RESULT: PASS
bash ~/zdr-p8-raw/<RunId>/gate-apply.sh                                      # inventory CLEAN, plan 96, plan_assert PASS, rồi apply
```

Dừng ngay, không apply, nếu một dòng nào sai. `gate-apply.sh` tự dừng khi MFA còn dưới 2.400 s.

## 4. Thứ tự trong window P9-1

| # | Việc | Lệnh | Ước (phút) |
|---|---|---|---|
| 0 | Cổng và apply base | mục 3 | 30 |
| 1 | Dựng platform | `bash ~/zdr-p8-raw/<RunId>/up.sh` (bước 1–7, chạy lại được từ bước bất kỳ) | 15 |
| 2 | Export `includeIdle` (A3) | `export_metrics.sh --context zdr-eks --transport port-forward --start <đầu window> --end <bây giờ> --out <thư mục raw>` | 5 |
| 3 | Warm-up RAG | `q.sh "h1 901"` với `WARMUP=1` | 3 |
| 4 | Suite | `suite-control.sh`, rồi `q.sh "suite 1 <file control>"` | 17 |
| 5 | H1 ×20 | `q.sh "h1 1" … "h1 20"` (chuỗi một lần; dừng ở MFA thì bạn làm mới, chạy tiếp từ trial in ra) | 60 |
| 6 | RAG gõ tay ×5 | `q.sh "baseline_manual 1 rag <phiếu-1>"` …; bạn gõ `BASELINE_RAG_MANUAL.md` trong terminal của bạn, Claude điền phiếu | 75 |
| 7 | Evidence | `docs/evidence/p9/P9-T2_WINDOW_20261210.md`: duyệt, cổng, danh sách run, độ lệch, chi phí ước | 10 |
| 8 | Dọn | `RUN_ID=… EXPIRES_AT=… bash infra/p8-window/down.sh` → `RESULT: CLEAN` | 25 |

Luật trong window:
- Trial hỏng sau `t0` vẫn tính, chạy tiếp trial kế. Trial bị `SAFETY_ABORT_BEFORE_T0` thì sửa đúng trạng thái sai rồi chạy
  số thay thế kế tiếp cùng tính chẵn lẻ, từ 21 trở lên (A5 L2); không chạy lại số cũ.
- Lỗi harness: ghi lại, **không hotfix** (D3). Thoát mã 3 (quarantine T12): ghi run bằng tay, chạy tiếp.
- Không hỏi bạn câu tự kiểm hay dự đoán. Chỉ hỏi duyệt, nhắc MFA, nhắc gõ tay.
- Làm mới MFA chỉ khi không lệnh nào đang chạy. Trước khi bạn rời máy, Claude chỉ xếp những trial vừa với MFA còn lại.

## 5. Các window sau (đơn riêng, điền mục 1)

| Window | RunId đề xuất | Thứ tự (freeze §5, A5) | Ước | Trần đề xuất |
|---|---|---|---|---|
| P9-2 | `P9-L3-20261210-02` | `h2 902` warm-up; cặp 1 baseline→`h2 1 p1`; cặp 2 `h2 2 p2`→baseline; cặp 3 baseline→`h2 3 p3`; `h2 4…10` | 6,1 h, 3,3 USD | 4,3 USD |
| P9-3 | `P9-L3-20261211-01` | `h2 903`; cặp 4 `h2 11 p4`→baseline; cặp 5 baseline→`h2 12 p5`; `h2 13…20` | 5,2 h, 2,8 USD | 3,6 USD |
| P9-4 | `P9-L3-20261211-02` | 2 lab; `h4 904 M3` smoke; `h4 1…20 M3`; `h6 1…5` (bạn gõ 2 xác nhận mỗi trial) | 6,4 h, 4,0 USD | 5,2 USD |
| P9-R | `P9-L3-20261212-01` | chỉ khi bị kích hoạt: `h2 905`; cặp 6–8 với `h5_pair 96/97/98 p6/p7/p8 reserve` | ≤ 4,5 h, 2,6 USD | 3,4 USD |

Arm baseline batch (50 phút): bắt đầu với MFA mới; bạn làm mới MFA ngay sau 30 phút chờ idle, trước bước 7 của
`BASELINE_BATCH_MANUAL.md`. Trial H2 sau một arm chờ cost window của arm đó đóng (§15.5).

Tổng bốn trần đề xuất 15,6 USD (cộng P9-R 19,0) vượt trần P9 17 USD chỉ khi mọi window đều chạm trần; Claude kiểm tổng
ước đã tiêu ở mỗi cổng và dừng nếu window kế tiếp có thể làm vượt 17 USD.

## 6. Sau mỗi window

| Khi | Việc | Ai |
|---|---|---|
| ngay | Evidence window; chép raw sang chỗ thứ hai (D5); PR evidence với bundle đã redact | Claude, bạn chép và merge |
| hôm sau | Inventory trễ `down.sh 8 8`; bạn đọc trang Bills tháng (credits theo dịch vụ), Claude lấy hiệu so với lần đọc trước; Bills không tách theo ngày hay `RunId` (Cost Explorer nằm ngoài luật SPEC), nên dòng EKS (0,10 USD/giờ cluster) phải khớp số giờ cluster, dư ra thì có thể còn sót tài nguyên. Áp dụng cho mọi window: P9-1, P9-2, P9-3, P9-4, P9-R | Claude chạy inventory và nhắc Bills, bạn đọc Bills |
| 12/12 | Bills tổng của P9, analysis, chốt dataset (P9-T5) | bạn đọc Bills, Claude chạy |

## 7. Hoàn tác

Window đã dựng thì dọn bằng `P8_WINDOW_TEARDOWN.md`. File này chỉ là tài liệu: bỏ thì revert commit thêm nó.
Trial chính thức đã chạy thì không xoá, không chạy lại (SPEC-P9 negative boundary 3).
