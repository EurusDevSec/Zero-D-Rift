# DRF-90 (P7-T5): bản audit nghiệm thu P7 (02/12/2026)

> **TL;DR** · Window `P7-L3-20261202-01` (02/12, riêng P7, không ghép P8): stack 96 tài nguyên, smoke trên Spot, 3 baseline RAG và 1 baseline batch do owner gõ, export trước teardown, inventory `CLEAN` ·
> Kịch bản §4 trên EKS: **4/8 đạt**, **3 một phần** (idle cost không có trong export; metrics stack chưa đọc PV/identity trên EKS; input chi phí không có hash), **1 chưa có** (chi phí cố định của window chưa tính) ·
> Chi phí tính được: smoke **0,005295 USD**, baseline batch **0,088935 USD**; Bills `PENDING` tới 03/12 ·
> Owner tính tay run smoke khớp calculator tới 6 chữ số · Codex review của bản này **chưa làm** (yêu cầu ở `P7_CODEX_REVIEW_REQUEST_20261202.md`) · teach-back §7 chưa làm ·
> **Kết luận:** P7 **chưa đạt về kỹ thuật**: còn kịch bản 5, inventory trễ, Bills và review độc lập. Teach-back có thể làm sau 09/12.
> Mục lục: 1 Quy tắc §8 · 2 Run và phiên bản · 3 Kịch bản §4 · 4 Ba nguồn chi phí · 5 Giới hạn · 6 Review độc lập ·
> 7 Inventory trễ và billing · 8 Học và teach-back · 9 Việc còn lại

- SPEC: `.agent/specs/SPEC-P7_COST_OBSERVABILITY_AND_BASELINE.md` §4, §5 P7-T5, §7, §8.
- Evidence gốc:
  - L3: [`P7-T5.1_L3_WINDOW_20261202.md`](P7-T5.1_L3_WINDOW_20261202.md), run output đã che ở `experiments/runs/P7-L3-20261202-01/`.
  - L2: [`P7-T2.1_L2_KIND_OPENCOST_20261128.md`](P7-T2.1_L2_KIND_OPENCOST_20261128.md), [`P7-T2.2_EXPORT_DRYRUN_20261128.md`](P7-T2.2_EXPORT_DRYRUN_20261128.md).
  - L0: [`P7-T3-T4_LOCAL_20261128.md`](P7-T3-T4_LOCAL_20261128.md) (30 unit test SYNTHETIC hiện có, chạy trong CI).
  - Tính tay: [`P7-T1_HAND_PAIR_20261202.md`](P7-T1_HAND_PAIR_20261202.md), [`P7-T1_MICROLAB_SHEET.md`](P7-T1_MICROLAB_SHEET.md).
- Người viết: Claude (Opus 5.5). Bản này **không** phải review độc lập.
- Đã che: account ID, ARN, IP, endpoint, tên node (chỉ dùng pseudonym `node-xxxxxxxx` của export), instance ID, ID tài nguyên AWS thuộc account (luật `aws-resource-id`: `lt-`, `sg-`, `subnet-`, `vpc-`, `vol-`…).
- **Giữ lại có chủ đích:** AMI ID công khai của AWS (nhãn `eks_amazonaws_com_nodegroup_image` trong export). Đây là image EKS-optimized do AWS phát hành, ai cũng tra được, không gắn với account; `export_redact.py` giữ `ami-` có chủ đích và có test (`test_resource_ids_are_scrubbed_but_ami_stays`).
- Mọi run là dry run (`official=false`, `WARMUP_NOT_OFFICIAL`). Kết quả batch mang nhãn `CPU_SUBSTITUTE_FOR_GPU` (ADR-0009). Bản này không đưa ra kết luận nào về mức tiết kiệm: H5 đo ở P9.

## 1. Quy tắc hoàn thành P7 (SPEC §8)

| Điều kiện §8 | Trạng thái | Bằng chứng |
|---|---|---|
| Mọi kịch bản §4 có bằng chứng L3 | **chưa đạt**: 4 đạt, 3 một phần, 1 chưa có | mục 3 |
| Chi phí một run thật: calculator và owner tính tay ra cùng số | **đạt**: run smoke, 0,005295 USD, khớp 6 chữ số (02/12). Micro-lab T1 (hai arm, saving ratio) vẫn chưa làm; không phải điều kiện §8 | `P7-T1_HAND_PAIR_20261202.md` |
| Ba nguồn đã so, billing đã đối chiếu hoặc ghi rõ `PENDING` | **đạt với `PENDING`**: computed và OpenCost đã so (mục 4); Bills `PENDING` tới 03/12 | mục 4, 7 |
| Mỗi baseline do owner chạy một lần, sheet đầy đủ | **đạt**: RAG ×3 (PASS 6/6 mỗi lần), batch ×1 (PASS) | `sheets/`, window §3 |
| Profile đã ghi | **đạt**: `batch-cpu-small-v1` `LOCKED_20261128`, trước mọi số chi phí; baseline batch dùng đúng `m5.large` On-Demand và hold 1.800 s | `experiments/profiles/batch-cpu-small-v1.json` |
| Teardown và inventory trễ sạch | teardown **đạt** (`RESULT: CLEAN` 09:56Z); inventory trễ **chưa** (03/12) | window §1 F, mục 7 |
| Review độc lập ghi finding và giới hạn | **chưa**: yêu cầu Codex đã soạn | mục 6 |
| Owner đạt `PRACTICED` + `EXPLAINED` (phép tính chi phí, allocation OpenCost, phương pháp baseline) | **chưa**: teach-back §7 chưa làm; Claude không tự nâng | mục 8 |

**Kết luận:** P7 **chưa đạt về kỹ thuật**. Trong phần việc của Claude còn: kịch bản 5 (tính chi phí cố định của window, cùng ngày với Bills), inventory trễ, và Codex review của bản này. Kịch bản 1, 2, 3 chỉ đạt một phần trên window này; phần thiếu (đọc PV/identity, dòng idle, hash input) được sửa trong công cụ trước window P8 và kiểm lại ở đó, hoặc owner chấp nhận làm giới hạn. Phần của owner: đọc Bills, teach-back.

## 2. Run, revision và phiên bản

| Mục | Giá trị |
|---|---|
| Window | `P7-L3-20261202-01`, ngày 02/12. Owner duyệt: "đã merge hãy chạy window ngay bây giờ"; hard end 10:30Z, trần 3,5 USD |
| Khác SPEC | SPEC dự kiến window chung P7+P8 ngày 29/11; thực tế chạy **riêng P7** ngày 02/12. P8 cần window riêng |
| Revision lúc apply | `main` sau #110, #111, #114 (`a2603de`). Trong window merge thêm #115 (export qua port-forward), #116 (collector bỏ CR), #112/#113 (bật/tắt batch của tenant-a cho smoke) |
| Revision hiện tại | `main` `14d5b45` (sau #117–#120: evidence, redaction, tính tay) |
| Terraform | apply 96; destroy 67 + 28 (destroy bị ngắt và phục hồi, window §4 mục 13); state 0 |
| Kubernetes | EKS 1.35, 2 × `m6i.large` system |
| Prometheus / OpenCost | chart `prometheus` 30.0.1 (app v3.16.0) / chart `opencost` 2.5.35 (app 1.121.5), image theo digest (`P7-T2.1` §1) |
| Node batch | smoke: Karpenter, Spot `m5.large`, us-east-1a; baseline: On-Demand `m5.large` do owner tạo bằng CLI (D7) |

## 3. Kịch bản §4 → bằng chứng

| Kịch bản §4 | L0/L2 | L3 (EKS, 02/12) | Trạng thái |
|---|---|---|---|
| 1. Metrics stack được pin và có giới hạn | `check.sh` mục 24 (8 đột biến đều bị bắt); kind: không PVC, không annotation IAM, `imageID` = digest | Hai app Healthy qua Argo CD từ cùng manifest đã pin; OpenCost có giá node (series `opencost_node_hourly_cost`); platform smoke PASS; batch suite B02–B05, B14 PASS | **một phần**: trên EKS **không đọc lại** số PVC và annotation ServiceAccount (chỉ dựa vào manifest và kind). Golden path RAG **của platform** không chạy trong window; chỉ có baseline RAG thủ công |
| 2. Thấy allocation khi workload chạy | kind: một dòng mỗi namespace | `allocation_namespace.json`: dòng `tenant-a`, `tenant-b` với `cpuCost` và `ramCost` tách riêng; export 19 file, `hashes.sha256` OK, lúc 08:50:28Z, trước teardown (08:51:23Z) | **một phần**: export **không có dòng idle** (query allocation không bật idle). Idle chỉ suy ra từ idle capture: node 0,192 USD/h, allocation 0,0772 USD/h. Allocation tính trên cả window export, không riêng cửa sổ smoke |
| 3. Chi phí run tính từ dữ liệu thô | 30 test; thiếu giá hay thiếu giờ kết thúc → `Refused` | `smoke/cost/cost_input.json` → 0,005295 USD; owner tính tay ra cùng số. Từ chối thật trên EKS: lần collect đầu bị từ chối vì CR trong danh sách instance (`smoke-attempt1-refused`, #116) | **một phần**. Đạt: kết quả bằng bài tính tay; thiếu giá hay thiếu giờ kết thúc thì từ chối. Thiếu: kịch bản đòi mọi input có nguồn, thời điểm **và hash**. `cost_input.json` chỉ ghi nguồn giá On-Demand (Price List) và thời điểm các segment Spot; không ghi lúc thu thập; **không có hash nào**, vì `collect_timeline.sh` xoá thư mục input thô khi thoát (`trap … rm -rf "$RAW"`) mà không băm trước. Không bù được cho window này. Sửa collector trước window P8 (mục 9) |
| 4. So ba nguồn trung thực | — | computed và OpenCost cho cả hai node batch (mục 4); Bills `PENDING` | **đạt với `PENDING`** |
| 5. Chi phí cố định vẫn thấy | `cost_calc.py window` có test | idle capture: Pod workload bằng 0, OpenCost vẫn phân bổ 0,01931 USD/15 phút. **Chưa** chạy `cost_calc.py window` cho window này; dòng P7 trong `COST_LEDGER.md` vẫn ghi window chung 29/11 | **chưa có** (làm 03/12 cùng Bills) |
| 6. Baseline RAG tái lập được | runbook, sheet mẫu | 3 lần, 142/151/149 s, mỗi lần PASS 6/6. Lần 1 cleanup hỏng (RUN_ID không export); chạy lại cleanup lúc 07:25:19Z, role, schema, secret đã xoá; bucket 404 | **đạt**. Lỗi runbook đã sửa (#117) |
| 7. Baseline batch tái lập được | runbook | marker 5/5, 11 checkpoint, queue 0 0; hold 08:09:23 → 08:39:23 (1.800 s); node xoá, đếm instance và volume `0 0` lúc 08:44:02Z | **đạt**. 31 tương tác, khoảng 10 là sửa lỗi runbook (§4 mục 5–8 của window) |
| 8. Teardown giữ evidence | thứ tự teardown | export 08:50:28Z → teardown từ 08:51:23Z; controller, Kyverno (8 webhook mồ côi, xoá theo label), Argo CD, destroy; `inventory.sh` `RESULT: CLEAN` 09:56:12Z; đếm trực tiếp theo tag đều 0 | **đạt**; inventory trễ 03/12 |

## 4. Ba nguồn chi phí (D4, D5; contract `COST_MEASUREMENT.md` §6)

OpenCost tính từ export: giá node theo giờ × khoảng node có trong series (bước 30 s). Computed lấy từ `cost_calc.py`.

| Node (pseudonym) | Capacity | Computed (compute) | OpenCost | Chênh | Nguyên nhân đã đăng ký |
|---|---|---|---|---|---|
| smoke `node-2ffb4742` | Spot, 426 s tính tiền | 0,005041 (giá Spot 0,0426) | 0,010400 (giá 0,095996, 390 s) | OpenCost ≈ 2,06 × | **C2 xác nhận**: series `opencost_node_is_spot` = 1 nhưng OpenCost vẫn dùng giá On-Demand. Thêm **C1**: series có 390 s, EC2 tính 426 s |
| baseline `node-a330f37c` | On-Demand, 3.262 s tính tiền | 0,086987 | 0,085596 (3.210 s) | −1,6 % | **C1** (node vào Kubernetes trễ hơn lúc EC2 launch) |
| AWS Bills | — | — | — | `PENDING` | đọc 03/12; dung sai D5: max(5 %, 0,02 USD) theo window |

Volume gp3 nằm trong computed (0,000254 smoke; 0,001948 baseline) và không có trong OpenCost node cost.

Hệ quả cho P9: với node Spot, OpenCost **không** phải số chi phí. Đúng như D3 và S4 dự báo; SPEC §12 S4 có thể chuyển phần Spot từ `UNVERIFIED` sang `OBSERVED_20261202`.

## 5. Giới hạn

1. **CPU thay cho GPU** (ADR-0009). Không có kết luận GPU.
2. **Một window, một smoke, một baseline batch.** Thời gian và tương tác chỉ là mẫu cho kế hoạch P9, không phải số đo thống kê.
3. **Baseline batch có tương tác sửa lỗi**: khoảng 10 trên 31 là do lỗi runbook (AMI path, `file://` trên Windows, `wait` theo selector, `FAIL_PROFILE`). Đã sửa (#117). P9 phải tách số tương tác "đúng runbook" và "sửa lỗi".
4. **RAG lần 3 chạy nhầm** (định chạy batch); giữ làm mẫu, không tính là lần chính thức.
5. **Export phải sửa redaction sau window**: launch template ID lọt qua; đã thêm luật và `--rescrub`, không sửa tay (#118). Bản trước rescrub nằm ngoài repo.
6. **Destroy bị ngắt** khi máy ngủ; phục hồi bằng `force-unlock` + `state push`, có duyệt của owner (window §4 mục 13). Kết quả cuối vẫn sạch.
7. **Tagging API** còn bản ghi cũ (fleet, instance, ENI…), như P6; đếm trực tiếp đều 0.
8. **Trạng thái cost allocation tag** (`Project`, `RunId`) owner chưa báo lại (window §4 mục 11). Nếu chưa bật, Bills chỉ đối chiếu được theo window, không theo run.
9. **Review trước window** không có (window §4 mục 3); các PR trong window (#115, #116) cũng chưa có review độc lập.

## 6. Review độc lập (Codex)

**Chưa làm.** Yêu cầu: [`P7_CODEX_REVIEW_REQUEST_20261202.md`](P7_CODEX_REVIEW_REQUEST_20261202.md). Phạm vi gồm bản audit này, code đổi trong và sau window (#115, #116, #117, #118), và câu hỏi "có claim nào vượt quá dữ liệu đã lưu không". Owner dán prompt vào Codex và chép nguyên văn kết luận vào file đó.

## 7. Inventory trễ và billing

**`PENDING` (03/12).**

- Inventory trễ: owner làm mới MFA, Claude chạy `infra/terraform/scripts/inventory.sh` (chỉ đọc), ghi giờ và kết quả vào đây.
- Bills: owner đọc Bills theo dịch vụ (gross), lần đọc trước là 27/11. Phần của P7 = hiệu hai lần đọc (C7). Trong khoảng này còn có các ngày không có window, nên số là cận trên.
- Sau đó: `cost_calc.py window` cho window này (kịch bản 5), thêm dòng P7 vào `COST_LEDGER.md` (append; dòng "P7 + P8 29/11" ghi rõ là window không diễn ra), đối chiếu D5 cho variable compute.

## 8. Học và teach-back §7

- Phép tính chi phí: owner tính tay run smoke thật và khớp (02/12), cần hai gợi ý đổi đơn vị (giờ → giây, tháng → giây). Micro-lab hai arm và saving ratio: chưa làm.
- Allocation OpenCost và phương pháp baseline: owner đã chạy baseline, chưa giải thích lại.
- Teach-back §7 (7 câu) chưa làm. Có thể sau 09/12, trước bảo vệ; tới lúc đó P7 cùng lắm là "đạt về kỹ thuật".
- Claude **không** tự nâng trạng thái học.

## 9. Việc còn lại

| Việc | Ai | Khi nào |
|---|---|---|
| Codex review bản audit và #115–#118 | owner dán, Codex review, Claude sửa | 02–03/12 |
| Inventory trễ | Claude (owner làm mới MFA) | 03/12 |
| Bills, trạng thái cost allocation tag (chỉ đọc) | owner | 03/12 |
| `cost_calc.py window`, dòng P7 trong ledger, đối chiếu D5, cập nhật mục 1, 3, 7 | Claude | 03/12 sau Bills |
| Export bật idle (`includeIdle`) cho P8/P9 | Claude | trước window P8 |
| Collector ghi `collected_at_utc` và sha256 của từng file input thô vào output đã che, trước khi xoá thư mục thô (kịch bản 3) | Claude | trước window P8 |
| Teach-back §7 | owner | sau 09/12 được |
| Micro-lab hai arm và saving ratio (không bắt buộc cho §8) | owner | tuỳ chọn |
