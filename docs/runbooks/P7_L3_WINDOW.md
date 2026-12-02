# P7 L3 window riêng trên EKS: đơn xin duyệt và luồng chạy (DRF-89, P7-T5.1)

> **TL;DR**
> - **Để làm gì:** lần đầu đo chi phí thật trên EKS. Dựng lại nền tảng P6 cùng Prometheus và OpenCost, rồi làm 4 việc:
>   1. xem nền tảng tốn bao nhiêu khi không chạy gì;
>   2. chạy 1 batch smoke qua nền tảng;
>   3. bạn tự chạy 2 baseline làm tay (RAG, batch);
>   4. xuất số liệu trước khi dọn sạch.
> - **Trạng thái:** **sẵn sàng khi được duyệt** (02/12). Owner chọn ngày 02/12 chạy window **riêng** cho P7, không chờ P8.
> - **Chi phí:** ước tính ≈ 2,5 USD; đề xuất trần 3,5 USD (mục 7, cần bạn duyệt vì D12 chỉ có 2 USD cho phần P7 của window chung).
> - **Liên quan:** SPEC-P7 §5 P7-T5, §4, D4, D5, D7–D9, D12. Runbook nền: `P6_L3_WINDOW.md` (B, F, §4, §6),
>   `P4_RAG_SANDBOX.md` (C, D, E), `P7_L2_KIND_METRICS.md` (§3, §5), `BASELINE_RAG_MANUAL.md`, `BASELINE_BATCH_MANUAL.md`.

Mọi kết quả batch mang nhãn `CPU_SUBSTITUTE_FOR_GPU` (ADR-0009). Window này là **dry run** (`official=false`): không có cặp
H5 chính thức nào. Một cặp chính thức cần đúng profile ở cả hai arm và thuộc chiến dịch P9.

Ví von: P6 dựng xong xưởng làm theo đơn. P7 gắn **đồng hồ điện** vào từng phòng (Prometheus đếm, OpenCost quy ra tiền),
rồi cho xưởng chạy một đơn bằng máy (nền tảng) và một đơn bằng tay (baseline), để lần sau so được tiền và số thao tác.

## 1. Đơn xin duyệt

Không ghi account ID, IP, ARN, queue URL, host RDS hay tên node vào đây, vào chat hay vào Linear.

```
WINDOW REQUEST — P7 L3 (riêng, không gộp P8)
RunId:             P7-L3-YYYYMMDD-01
Bắt đầu:           YYYY-MM-DD HH:MM Asia/Saigon (UTC+7) = giờ đó − 7 giờ theo UTC  ← bạn chọn
                   ví dụ 14:00 Asia/Saigon = 07:00Z; kết thúc 19:00 Asia/Saigon = 12:00Z
UTC dùng ở:        EXPIRES_AT, run.tfvars expires_at, tag ExpiresAt (luôn có hậu tố Z); kiểm bằng `date -u -d "<giờ Z>"`
Kết thúc cứng:     bắt đầu + 5 giờ; tag ExpiresAt = giờ này, dạng UTC ...Z
Freeze-new-create: kết thúc cứng − 1,5 giờ (sau giờ này không tạo node, không bật request)
Teardown owner:    HoangLV, có mặt suốt window
Người chạy:        Claude (dựng, smoke, export, dọn); owner gõ hai baseline và merge hai PR request
Git revision:      main = <điền ở cổng>; không sửa code trong window
Node system:       2 × m6i.large (như P6)
Node batch:        tối đa 1 node Karpenter (smoke) + 1 node baseline m5.large On-Demand (CLI), không chạy cùng lúc
Plan:              <N> to add, 0 to change, 0 to destroy; shape sha256 <điền ở cổng>
Ước tính:          ≈ 0,45 USD/giờ stack × 5 giờ + node batch ≈ 0,2 → ≈ 2,5 USD
Trần P7:           3,5 USD gross cho window này và mọi lần thử lại (thay D12, cần owner duyệt)
P7 đã tiêu:        0 (mọi việc P7 trước đó chạy trên kind)
Owner duyệt:       "Duyệt window P7-L3-YYYYMMDD-01, trần 3,5 USD" (gõ trong chat)
Tag phân bổ (D5):  Active | chưa Active → duyệt riêng hay không, xem §3 (không nằm trong câu duyệt window)
```

Chỉ apply khi đủ cả năm điều kiện:
- plan khớp shape hash;
- danh tính đúng;
- còn dưới trần;
- window đang mở;
- bạn đã duyệt đúng RunId.

## 2. Việc trước window (Claude, không AWS)

| # | Việc | Xong khi |
|---|---|---|
| W0 | PR này: `window.sh` P4 nhận `P7-L3-*` (cleanup của baseline RAG), `window.sh` P6 và `batch-suite.sh` nhận `P7-L3-*`; baseline batch đọc queue từ `batch-config` | Merge trước cổng |
| W1 | Soạn sẵn PR "window P7: bật tenant-a batch": chuyển `gitops/requests/disabled/tenant-a-batch.yaml` lên `gitops/requests/`. **Không merge trước window** | PR draft; bạn merge ở C1 |
| W2 | Soạn sẵn PR "window P7: tắt tenant-a batch": chuyển file về `disabled/`. Bắt buộc trước baseline batch, vì ScaledJob của tenant-a sẽ giành message của baseline | PR draft; bạn merge ở C5 |
| W3 | Hai request RAG (`tenant-a-docs-qa`, `tenant-b-docs-qa`) **giữ bật** như main hiện tại: chúng là lần chạy RAG của đường nền tảng để so với baseline RAG | Không cần PR |

## 3. Cổng T−30 (chỉ đọc, có MFA)

Làm y `P6_L3_WINDOW.md` §4. Khác biệt:
- `run.tfvars` dùng `run_id` và `expires_at` của đơn này;
- hai cờ platform vẫn `true`.

Kiểm thêm:

| Kiểm | Phải thấy |
|---|---|
| Quyền tạo node baseline (D7) | `aws ec2 run-instances --dry-run …` với đúng tham số của `BASELINE_BATCH_MANUAL.md` bước 2 (AMI, subnet và SG đọc **sau** apply, nên kiểm này làm ở B6) in `DryRunOperation`. `UnauthorizedOperation` thì dừng: thiếu `ec2:RunInstances` hoặc `iam:PassRole` cho instance profile node, phải sửa IAM (cần bạn duyệt riêng) |
| Giá | On-Demand **và** Spot 7 ngày qua của cả ba type smoke có thể nhận (`m6i.large`, `m5.large`, `c6i.large`, allowlist của NodePool P6) và On-Demand `m5.large` cho baseline. Ước tính §7 dùng giá **cao nhất** trong ba type cho node smoke. Lệch > 20 % so với §7 thì tính lại ước tính và trần trước khi apply |
| Tag phân bổ chi phí (D5) | **Bạn** mở Billing → Cost allocation tags và chỉ **đọc** trạng thái `Project`, `RunId`. `Active` thì ghi vào đơn. Chưa `Active`: Claude **không** bật và runbook **không** tự bật (SPEC-P7 biên âm 7: thay đổi billing của account cần bạn duyệt đúng thay đổi đó). Bạn chọn một trong hai: (a) gõ "Duyệt bật cost allocation tag Project và RunId" rồi tự bật trong console; tag chỉ áp cho usage từ lúc bật, nên ghi giờ bật vào evidence; (b) không bật: window vẫn chạy, đối soát chỉ ở mức window theo ngày (phương án thay thế của D5), ghi thành lệch trong evidence |
| Prometheus và OpenCost trong Git | `bash gitops/check.sh` PASS (gồm luật 24: digest, không PV, không danh tính AWS) |

## 4. Luồng window

```
B Dựng (1 g)        P6 §5 B đủ các bước + P4 db-init, platform-config → Prometheus, OpenCost Healthy, có giá node
I Nghỉ (15 ph)      không workload nào: ghi IDLE_START, IDLE_END
C Smoke (40 ph)     merge W1 → batch-suite run (tenant-a, Spot) → node bị thu hồi → collect_timeline → merge W2 → cleanup
R Baseline RAG      bạn gõ BASELINE_RAG_MANUAL.md từ 0 tới 8; Claude ghi phiếu
(40 ph)
T Baseline batch    bạn gõ BASELINE_BATCH_MANUAL.md từ 0 tới 8 (gồm giữ node 1.800 s); Claude ghi phiếu
(1 g 15 ph)
X Xuất (15 ph)      export_metrics cả window; timeline và cost_calc cho smoke và baseline
F Dọn (45 ph)       P6 §5 F đủ các bước; inventory CLEAN
```

**Làm mới MFA:** như `P5_L3_WINDOW.md` mục 5, chỉ khi Claude báo không còn lệnh nào đang chạy. Trước giữ node 1.800 s và
trước `terraform destroy`, làm mới nếu phiên còn dưới 30 phút.

### B. Dựng

1. Làm `P6_L3_WINDOW.md` §5 B, bước 1 tới 5:
   - Argo CD và platform;
   - annotate IRSA của P4 và P6;
   - KEDA, Karpenter;
   - `batch-config`;
   - purge rồi đợi 60 s.

   Dùng `RUN_ID=P7-L3-…`.
2. Vì hai request RAG đang bật, chạy tiếp `P4_RAG_SANDBOX.md` E: `window.sh db-init` rồi `window.sh platform-config`.
   Baseline RAG đọc `platform-config`. **Phải thấy:** hai sandbox `docs-qa` `ACTIVE`; probe của mỗi sandbox `RESULT: PASS`.
   Ghi giờ merge-to-ready nếu đọc được: đó là lần chạy RAG của nền tảng.
3. App `zdr-prometheus` và `zdr-opencost` `Synced Healthy`. Làm `P7_L2_KIND_METRICS.md` §3 với `K="kubectl --context $CTX"`,
   nhưng các truy vấn `get --raw …/proxy` thay bằng port-forward (proxy treo trên EKS). Mở forward Prometheus và định nghĩa `pq` bằng curl:
   ```bash
   (timeout 900 kubectl -n prometheus-system port-forward svc/prometheus-server 19090:80 >/dev/null 2>&1 &); sleep 5; pq(){ curl -s -G 'http://127.0.0.1:19090/api/v1/query' --data-urlencode "query=$1"; echo; }
   ```
   Rồi chạy ba truy vấn của §3 (`up{job="opencost"}`, `sum(node_total_hourly_cost)`, CPU theo namespace) bằng `pq` này. Bảng allocation dùng forward OpenCost như bước I.
   Kiểm metrics stack trên EKS (SPEC-P7 kịch bản 1; thêm sau audit 02/12): không PVC, không danh tính AWS, chỉ workload đã duyệt, image theo digest.
   ```bash
   bash experiments/lib/metrics_stack_check.sh --context "$CTX" | tee "$HOME/zdr-p7/metrics-stack-check-$RUN_ID.txt"
   ```
   **Phải thấy:** sáu dòng `PASS M1`…`M6` và `RESULT: PASS`. Ghi luôn kết quả probe của hai sandbox `docs-qa` ở bước 2 vào evidence.
   Không in context:
   ```bash
   export CTX="$(kubectl config current-context)"; K="kubectl --context $CTX"; echo ctx-set
   ```
   **Phải thấy:**
   - image đúng digest;
   - không PVC;
   - SA `opencost` không có annotation `eks.amazonaws.com/role-arn`;
   - `up{job="opencost"}` = 1;
   - `sum(node_total_hourly_cost)` **khác** 0.149 mặc định của kind.

   OpenCost đọc giá On-Demand công khai, nên với 2 node `m6i.large` số đúng là khoảng 2 × giá đọc ở cổng.

   Chưa có giá sau 15 phút thì ghi thành lỗi và đi tiếp: cost_calc không phụ thuộc OpenCost (D3, D4).
4. Ghi `WSTART` (mốc đầu của export):
   ```bash
   WSTART=$(date -u +%Y-%m-%dT%H:%M:%SZ); echo "WSTART=$WSTART"
   ```
5. Nếu chưa kiểm ở cổng: `run-instances --dry-run` của §3 ngay lúc này. Đọc AMI, subnet, SG như baseline bước 2. **Không** bỏ `--dry-run`.

### I. Nghỉ (đo chi phí khi không chạy gì)

1. Kiểm không có workload batch: `kubectl get nodeclaims` rỗng; `kubectl get scaledjob -A` rỗng.
2. Ghi `IDLE_START`, đợi 15 phút, ghi `IDLE_END`. Trong lúc đợi, hỏi OpenCost theo namespace:
   Trên EKS, proxy của API server **không** tới được cổng Pod (chỉ kubelet), nên dùng port-forward (window 02/12):
   ```bash
   (timeout 60 kubectl -n opencost port-forward svc/opencost 19003:9003 >/dev/null 2>&1 &); sleep 5; curl -s 'http://127.0.0.1:19003/allocation/compute?window=15m&aggregate=namespace&accumulate=true' | python -I -c 'import json,sys;d=json.load(sys.stdin)["data"][0];print({k:round(v["totalCost"],5) for k,v in d.items()})'
   ```
   **Đoán trước** (bạn): trong 15 phút không có workload, namespace nào tốn nhiều nhất?

   Lưu ý: OpenCost chỉ thấy node và Pod. EKS control plane, RDS, IPv4 công khai và NAT/IGW **không** có trong đó.
   Phần này vào nhóm chi phí cố định của sổ chi phí (ver3 §8.4).

### C. Smoke qua nền tảng (tenant-a, Spot)

Đặt biến cho suite như `P6_L3_WINDOW.md` §5 B cuối:
```bash
export MODE=eks OUT="$HOME/zdr-p7/batch-smoke-$RUN_ID.json"; mkdir -p "$HOME/zdr-p7"; S="bash gitops/tests/batch-suite.sh"
```

1. Bạn merge W1. Ghi `SMOKE_START` = giờ merge.
2. Đợi Argo kéo đúng commit (`P6_L3_WINDOW.md` C2), rồi chạy `$S run tenant-a smoke-1 spot`. **Phải thấy:** B02–B05 PASS; capacity type `spot`.
   Instance type là một trong `m6i/m5/c6i.large`: smoke không bị khoá `m5.large`, ghi type thật vào evidence.
3. Khi node đã biến mất và instance `terminated` (B05), ghi `SMOKE_END` rồi thu timeline **ngay**. EC2 chỉ giữ instance
   terminated khoảng 1 giờ:
   ```bash
   C=experiments/runs/$RUN_ID; AWS_PROFILE=zdr-tf bash experiments/lib/collect_timeline.sh --context "$CTX" --start "$SMOKE_START" --end "$SMOKE_END" --run-id "$RUN_ID-smoke" --out "$C/smoke" --arm optimized --roles batch
   ```
   ```bash
   python -I experiments/lib/cost_calc.py run "$C/smoke/cost/cost_input.json"
   ```
   **Phải thấy:**
   - `billed_seconds` ≥ 60;
   - giá Spot lấy từ lịch sử giá;
   - `billing: PENDING`;
   - không có instance ID trong `$C/smoke` (`grep -rE 'i-[0-9a-f]{8,}' "$C/smoke" || echo clean`).

   Lỗi ở bước này là lỗi của collector: ghi lại, **không** chặn các bước sau.
4. `$S b01 tenant-a smoke-1`: queue rỗng thì 0 Job mới, 0 node.
5. Bạn merge W2 (tắt tenant-a). Rồi `bash infra/p6-window/window.sh cleanup tenant-a smoke-1`. Kiểm như `P6_L3_WINDOW.md` E2:
   - `scaledjob_a: 0`;
   - `jobs_a: 0`;
   - `nodeclaims: 0`;
   - `visible=0 inflight=0`.

   Chưa đủ thì **không** sang T.

### R. Baseline RAG (bạn gõ)

Mở `BASELINE_RAG_MANUAL.md` và một bản sao của `BASELINE_INTERACTION_SHEET.md`. Bạn gõ từng lệnh; Claude ghi giờ và
đếm thao tác. Chạy cleanup (bước 8) trước khi sang T. Stop rule của runbook đó áp dụng nguyên.

### T. Baseline batch (bạn gõ)

Như R với `BASELINE_BATCH_MANUAL.md`. Ba điều riêng của window này:
- Bước 1 phải thấy `0 0 0`. Nếu ScaledJob của tenant-a còn, quay lại C5.
- Ngay sau bước 7 (instance `terminated`), Claude thu timeline của baseline. Tag `RunId` của node baseline là `BL-BATCH-…`,
  không phải RunId của window:
  ```bash
  AWS_PROFILE=zdr-tf bash experiments/lib/collect_timeline.sh --context "$CTX" --start "$T0" --end "$T1" --run-id "$RUN" --out "$C/baseline-batch" --arm baseline --roles baseline
  ```
  ```bash
  python -I experiments/lib/cost_calc.py run "$C/baseline-batch/cost/cost_input.json"
  ```
- Giữ node 1.800 s là một phần của profile (D9). Không rút ngắn để tiết kiệm tiền: rút ngắn thì cặp này không còn so được.

### X. Xuất số liệu (trước khi dọn)

```bash
WEND=$(date -u +%Y-%m-%dT%H:%M:%SZ); bash experiments/lib/export_metrics.sh --context "$CTX" --start "$WSTART" --end "$WEND" --out "$C/export" --run-id "$RUN_ID" --transport port-forward
```

```bash
cd "$C/export" && sha256sum -c hashes.sha256 --quiet && echo hashes-ok; cd - >/dev/null
```

**Phải thấy:** `hashes-ok`. Script tự từ chối ghi nếu thấy tên node, IP hay context của cluster (exit 3).
Bị từ chối thì **không** sửa tay file xuất: ghi lỗi, sửa luật ẩn danh sau window, và chỉ giữ phần đã qua kiểm.

### F. Dọn

Làm `P6_L3_WINDOW.md` §5 F đủ năm bước. Thêm:
- Trước F2, kiểm node baseline đã đi: `aws ec2 describe-instances --filters Name=tag:zero-drift.io/role,Values=baseline Name=instance-state-name,Values=pending,running,stopping,stopped,shutting-down --query 'length(Reservations[].Instances[])' --output text` ra `0`. Không phải `0` thì làm `BASELINE_BATCH_MANUAL.md` "Dọn khẩn" trước, vì instance tạo tay giữ SG và subnet, làm `terraform destroy` treo.
- Bucket của baseline (`zero-drift-batch-tenant-a-manual-1`, `zero-drift-rag-tenant-a-manual-qa`) đã xoá ở bước dọn của từng runbook; `inventory.sh` phải ra `RESULT: CLEAN`.
- Prometheus và OpenCost không giữ gì ngoài cluster (không PV, không bucket), nên đi cùng cluster.

## 5. Sau window

| Khi | Việc | Ai |
|---|---|---|
| ngay | Evidence `docs/evidence/p7/P7-T5.1_L3_WINDOW_<date>.md`: các mốc giờ, hai phiếu, kết quả cost_calc, export hashes, lỗi | Claude |
| ngày hôm sau | Inventory trễ; đọc Bills theo ngày và theo tag `RunId` → sổ chi phí rời `PENDING` hoặc ghi ngày đọc | bạn đọc, Claude ghi |
| sau Bills | Nghiệm thu `P7_ACCEPTANCE_AUDIT_<date>.md` + Codex review (DRF-90) | Claude, Codex |

## 6. Điều kiện dừng

Áp dụng `P6_L3_WINDOW.md` §6 (H1–H8) và stop rule của hai runbook baseline. P7 thêm (SPEC-P7 §5 P7-T5):

| # | Tình huống | Làm gì |
|---|---|---|
| Q1 | Một bước baseline cần credential mà đường nền tảng không dùng | Dừng baseline đó, ghi lại, không "mượn" quyền khác |
| Q2 | Giữ node baseline quá 1.800 s + 5 phút | Trả node ngay; run vẫn được ghi, kèm lệch giờ |
| Q3 | Tới giờ dừng mà còn capacity tạo tay (instance baseline, bucket baseline) | Dọn khẩn theo runbook baseline trước mọi bước khác |
| Q4 | Prometheus hoặc OpenCost làm node system thiếu chỗ (Pod platform `Pending`) | Tắt app `zdr-opencost` trước, rồi `zdr-prometheus`; platform quan trọng hơn số liệu. Ghi lại |
| Q5 | Ước tính gross chạm trần 3,5 USD | Xuất số liệu nếu còn kịp, rồi dọn |

## 7. Chi phí

| Khoản | USD/giờ | Nguồn |
|---|---|---|
| Stack P6 (EKS, 2 node system, RDS, IPv4, EBS) | ≈ 0,45 | `P6_L3_WINDOW.md` §7, đọc lại ở cổng |
| Node smoke (Spot, khoảng 15 phút; type cao giá nhất trong `m6i/m5/c6i.large`) | ≈ 0,05 | lịch sử giá Spot, đọc ở cổng |
| Node baseline `m5.large` On-Demand + gp3 20 GB (khoảng 50 phút) | ≈ 0,10 | COST_PLAN §5.2 (28/09), đọc lại ở cổng |
| Prometheus, OpenCost | 0 thêm | chạy trên node system có sẵn |
| **Tổng** | 5 giờ × 0,45 + khoảng 0,1 ≈ **2,4–2,6 USD** | dưới trần đề xuất 3,5 USD |

Đối chiếu: sổ chi phí đến 27/11 là 2,39 USD gross (P2–P6). Bills của window này chỉ đọc được ngày hôm sau.

## Undo

Runbook này không tạo gì ngoài window. Undo của window chính là bước F và `inventory.sh` `RESULT: CLEAN`.
Undo PR W0: `git revert` commit sửa run-id; các script trở lại chỉ nhận P4–P6.
