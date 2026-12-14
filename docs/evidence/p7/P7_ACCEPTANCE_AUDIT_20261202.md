# DRF-90 (P7-T5): bản audit nghiệm thu P7 (02/12/2026)

> **TL;DR** · Window `P7-L3-20261202-01` (02/12, riêng P7, không ghép P8): stack 96 tài nguyên, smoke trên Spot, 3 baseline RAG và 1 baseline batch do owner gõ, export trước teardown, inventory `CLEAN` ·
> Kịch bản §4 trên EKS: **8/8 đạt** (02/12: 7/8; kịch bản 1 đạt 07/12 ở P8-T0, `docs/evidence/p8/P8-T0_EKS_20261207.md`). Kịch bản 3 đạt sau khi thu lại input có hash, khớp hoàn toàn ·
> Chi phí tính được: smoke **0,005295 USD**, baseline batch **0,088935 USD**; cả window **≈ 1,435 USD** (tính được, chưa gồm log), trong đó cố định 1,34 USD gấp khoảng 14 lần phần biến đổi; Bills tháng 12 đã đọc (10/12: 21,19 USD credits) nhưng không tách được P7 ·
> Owner tính tay run smoke khớp calculator tới 6 chữ số · Codex 3 vòng: vòng 1 và 2 REQUEST CHANGES, mọi finding đã sửa; vòng 3 **APPROVE** (`P7_CODEX_REVIEW_REQUEST_20261202.md`) · teach-back §7 **xong 14/12** ·
> **Kết luận (cập nhật 10/12):** P7 **đạt về kỹ thuật**: kịch bản 1 đạt 07/12, inventory trễ CLEAN 03/12, Bills đã đọc (mục 7); review độc lập đã xong (Codex vòng 3 APPROVE). Chỉ còn teach-back §7.
> **Cập nhật 14/12:** teach-back §7 xong trong buổi teach-back gộp P7–P9 (`docs/evidence/p9/P9-T6_TEACHBACK_P7-P9_20261214.md`, PR #162 đã merge). Owner đạt `PRACTICED` + `EXPLAINED` cho cả ba mảng. **P7 hoàn thành** theo §8.
> Mục lục: 1 Quy tắc §8 · 2 Run và phiên bản · 3 Kịch bản §4 · 4 Ba nguồn chi phí · 5 Giới hạn · 6 Review độc lập ·
> 7 Inventory trễ và billing · 8 Học và teach-back · 9 Việc còn lại

- SPEC: `.agent/specs/SPEC-P7_COST_OBSERVABILITY_AND_BASELINE.md` §4, §5 P7-T5, §7, §8.
- Evidence gốc:
  - L3: [`P7-T5.1_L3_WINDOW_20261202.md`](P7-T5.1_L3_WINDOW_20261202.md), run output đã che ở `experiments/runs/P7-L3-20261202-01/`.
  - L3 thu lại input (kịch bản 3): [`P7-T5.2_SCENARIO3_RECHECK_20261202.md`](P7-T5.2_SCENARIO3_RECHECK_20261202.md).
  - L2: [`P7-T2.1_L2_KIND_OPENCOST_20261128.md`](P7-T2.1_L2_KIND_OPENCOST_20261128.md), [`P7-T2.2_EXPORT_DRYRUN_20261128.md`](P7-T2.2_EXPORT_DRYRUN_20261128.md).
  - L0: [`P7-T3-T4_LOCAL_20261128.md`](P7-T3-T4_LOCAL_20261128.md) (60 unit test SYNTHETIC hiện có, chạy trong CI).
  - Tính tay: [`P7-T1_HAND_PAIR_20261202.md`](P7-T1_HAND_PAIR_20261202.md), [`P7-T1_MICROLAB_SHEET.md`](P7-T1_MICROLAB_SHEET.md).
- Người viết: Claude (Opus 5.5). Bản này **không** phải review độc lập.
- Đã che: account ID, ARN, IP, endpoint, tên node (chỉ dùng pseudonym `node-xxxxxxxx` của export), instance ID, ID tài nguyên AWS thuộc account (luật `aws-resource-id`: `lt-`, `sg-`, `subnet-`, `vpc-`, `vol-`…).
- **Giữ lại có chủ đích:** AMI ID công khai của AWS (nhãn `eks_amazonaws_com_nodegroup_image` trong export). Đây là image EKS-optimized do AWS phát hành, ai cũng tra được, không gắn với account; `export_redact.py` giữ `ami-` có chủ đích và có test (`test_resource_ids_are_scrubbed_but_ami_stays`).
- Mọi run là dry run (`official=false`, `WARMUP_NOT_OFFICIAL`). Kết quả batch mang nhãn `CPU_SUBSTITUTE_FOR_GPU` (ADR-0009). Bản này không đưa ra kết luận nào về mức tiết kiệm: H5 đo ở P9.

## 1. Quy tắc hoàn thành P7 (SPEC §8)

| Điều kiện §8 | Trạng thái | Bằng chứng |
|---|---|---|
| Mọi kịch bản §4 có bằng chứng L3 | **đạt** 8/8 (cập nhật 10/12): kịch bản 1 đạt trên EKS 07/12 ở P8-T0 | mục 3; `docs/evidence/p8/P8-T0_EKS_20261207.md` |
| Chi phí một run thật: calculator và owner tính tay ra cùng số | **đạt**: run smoke, 0,005295 USD, khớp 6 chữ số (02/12). Micro-lab T1 (hai arm, saving ratio): owner làm xong 14/12, khớp `cost_calc.py` (`P7-T1_MICROLAB_SHEET.md`); không phải điều kiện §8 | `P7-T1_HAND_PAIR_20261202.md` |
| Ba nguồn đã so, billing đã đối chiếu hoặc ghi rõ `PENDING` | **đạt**: computed và OpenCost đã so (mục 4); Bills tháng 12 đã đọc 08/12 và 10/12 nhưng không tách được theo window, nên billing của P7 ghi rõ là tổng tháng (mục 7) | mục 4, 7 |
| Mỗi baseline do owner chạy một lần, sheet đầy đủ | **đạt**: RAG ×3 (PASS 6/6 mỗi lần), batch ×1 (PASS) | `sheets/`, window §3 |
| Profile đã ghi | **đạt**: `batch-cpu-small-v1` `LOCKED_20261128`, trước mọi số chi phí; baseline batch dùng đúng `m5.large` On-Demand và hold 1.800 s | `experiments/profiles/batch-cpu-small-v1.json` |
| Teardown và inventory trễ sạch | **đạt**: teardown `RESULT: CLEAN` 09:56Z; inventory trễ `RESULT: CLEAN` 03/12 08:19Z | window §1 F, mục 7 |
| Review độc lập ghi finding và giới hạn | **đạt**: Codex vòng 1 REQUEST CHANGES (1 MEDIUM, 1 LOW, đã sửa); vòng 2 REQUEST CHANGES (2 MEDIUM, đã sửa; không số P7 nào đổi); vòng 3 **APPROVE** PR #123 `5c8c5f9`, không finding mới. Finding và giới hạn ghi ở mục 5, 6 | mục 6 |
| Owner đạt `PRACTICED` + `EXPLAINED` (phép tính chi phí, allocation OpenCost, phương pháp baseline) | **đạt** (cập nhật 14/12): teach-back §7 ngày 14/12; phương pháp baseline đạt sau buổi ôn lại cùng ngày; owner chấp nhận khi merge PR #162 | mục 8; `docs/evidence/p9/P9-T6_TEACHBACK_P7-P9_20261214.md` §3, §5, §6 |

**Kết luận (cập nhật 10/12):** P7 **đạt về kỹ thuật**. Còn lại:
- ~~Kịch bản 1~~: **đạt 07/12** (P8-T0, window `P8-L3-20261207-01`): `metrics_stack_check.sh` `RESULT: PASS` M1–M6 và probe `docs-qa` của hai tenant PASS 7/7, trước mọi thay đổi P8 (`docs/evidence/p8/P8-T0_EKS_20261207.md`).
- ~~Inventory trễ, Bills~~: xong (mục 7).
- ~~Teach-back §7~~: **xong 14/12** (mục 8).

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
| 1. Metrics stack được pin và có giới hạn | `check.sh` mục 24 (8 đột biến đều bị bắt); kind: không PVC, không annotation IAM, `imageID` = digest | Hai app Healthy qua Argo CD từ cùng manifest đã pin; OpenCost có giá node (series `opencost_node_hourly_cost`); platform smoke PASS; batch suite B02–B05, B14 PASS | **đạt** (cập nhật 10/12): ở P8-T0 (window `P8-L3-20261207-01`, trước mọi object P8), `metrics_stack_check.sh` `RESULT: PASS` M1–M6 (không PVC, không annotation IRSA, không biến credential AWS, chỉ 4 workload được duyệt, mọi image theo digest, 5 Pod Running) và probe `docs-qa` tenant-a, tenant-b đều `RESULT: PASS` 7/7; cùng platform smoke và batch suite PASS đã ghi ở cột trước (`docs/evidence/p8/P8-T0_EKS_20261207.md`). Trạng thái 02/12, giữ làm lịch sử: **một phần**: trên EKS **không đọc lại** số PVC và annotation ServiceAccount (chỉ dựa vào manifest và kind). Golden path RAG của platform: sandbox `docs-qa` của hai tenant `ACTIVE` lúc 06:06:06Z (ghi trong chat của window), nhưng **kết quả probe không được ghi**. Sửa: `experiments/lib/metrics_stack_check.sh` (M1–M6: không PVC, không IRSA, không biến credential AWS, chỉ workload đã duyệt, image theo digest kể cả init container, mọi Pod thuộc workload đã duyệt, Pod chạy; 7 test). Sau Codex vòng 2, M4 đi theo chuỗi controller thật (namespace, kind, tên, UID): Pod → ReplicaSet → Deployment được duyệt, hoặc Pod → StatefulSet/DaemonSet được duyệt; ReplicaSet có tên giả giống workload được duyệt thì FAIL. Công cụ đã gắn vào `P7_L3_WINDOW.md` bước B3 cùng việc ghi probe. Danh sách workload được phép khớp đúng 4 controller thật trong export của window này |
| 2. Thấy allocation khi workload chạy | kind: một dòng mỗi namespace | `allocation_namespace.json`: dòng `tenant-a`, `tenant-b` với `cpuCost` và `ramCost` tách riêng; export 19 file, `hashes.sha256` OK, lúc 08:50:28Z, trước teardown (08:51:23Z) | **đạt** (idle tính lại). Export không có dòng `__idle__` vì query không bật idle. Idle tính lại từ chính số OpenCost đã export (`opencost_idle.py`, 7 test; thiếu `totalCost` thì từ chối, không coi là 0, theo Codex vòng 2; mỗi mẫu tính tới mẫu kế tiếp, không đủ một step, theo Copilot trên #122): node 0,60360 USD − đã phân bổ 0,21896 USD = **idle 0,38464 USD (63,7 %)** trong 06:10:50–08:49:28Z (`derived/opencost_idle.json`); khớp idle capture (khoảng 60 %). Export từ nay bật `includeIdle=true` (chưa chạy thử trên cluster). Allocation tính trên cả window export, không riêng cửa sổ smoke |
| 3. Chi phí run tính từ dữ liệu thô | 30 test; thiếu giá hay thiếu giờ kết thúc → `Refused` | `smoke/cost/cost_input.json` → 0,005295 USD; owner tính tay ra cùng số. Từ chối thật trên EKS: lần collect đầu bị từ chối vì CR trong danh sách instance (`smoke-attempt1-refused`, #116) | **đạt** (thu lại 02/12). Kết quả bằng bài tính tay; thiếu giá hay thiếu giờ kết thúc thì từ chối. Input gốc bị xoá khi thu thập mà không băm, nên lúc 12:47:40Z Claude đọc lại, chỉ đọc, từ nguồn AWS còn giữ: CloudTrail `RunInstances`/`TerminateInstances`/`CreateLaunchTemplate`, Spot price history, Price List (On-Demand và gp3), băm 9 file thô. So với hai `cost_input.json`: **MATCH** (2 instance tới từng giây, vai trò, zone, Spot/On-Demand, 20 GB; On-Demand, gp3, Spot 5/5 bản ghi), nên chi phí không đổi (`cost_input_recheck.py`, 12 test; Codex trên #124: vòng 1 có 3 MEDIUM, vòng 2 có 2 MEDIUM và 1 LOW về checker, đều đã sửa; vòng 3 **APPROVE** `53da6bd`, Codex chạy lại từ file thô và cũng ra MATCH; `recheck/cost_input_recheck.json`; [`P7-T5.2_SCENARIO3_RECHECK_20261202.md`](P7-T5.2_SCENARIO3_RECHECK_20261202.md)). File thô chứa ID nên ở máy owner, Git chỉ giữ hash. Collector từ nay tự ghi hash và lúc thu thập (PR #122) |
| 4. So ba nguồn trung thực | — | computed và OpenCost cho cả hai node batch (mục 4); Bills tháng 12 không tách được P7 (mục 7) | **đạt** (Bills là tổng tháng) |
| 5. Chi phí cố định vẫn thấy | `cost_calc.py window` có test | `cost_calc.py window` trên `window/window_input.json` → `window/window_cost.json`: cluster_fixed **1,214696**, data_storage **0,080788**, network **0,045444**, variable_compute **0,094231**, logging và other `NOT_COMPUTED` (theo Bills); tổng **1,435160 USD**. Giờ là **cận trên** lấy từ log Terraform (apply 05:42:03Z → destroy xong 09:55:57Z; node system từ 05:54:01Z); dung lượng ổ node system 20 GB là mặc định AMI, `UNVERIFIED`. Idle capture: workload bằng 0, OpenCost vẫn phân bổ 0,01931 USD/15 phút | **đạt** (Bills `PENDING`). Calculator sửa: hạng mục không có dòng ghi `NOT_COMPUTED`, không còn `0.000000` (biên âm 1) |
| 6. Baseline RAG tái lập được | runbook, sheet mẫu | 3 lần, 142/151/149 s, mỗi lần PASS 6/6. Lần 1 cleanup hỏng (RUN_ID không export); chạy lại cleanup lúc 07:25:19Z, role, schema, secret đã xoá; bucket 404 | **đạt**. Lỗi runbook đã sửa (#117) |
| 7. Baseline batch tái lập được | runbook | marker 5/5, 11 checkpoint, queue 0 0; hold 08:09:23 → 08:39:23 (1.800 s); node xoá, đếm instance và volume `0 0` lúc 08:44:02Z | **đạt**. 31 tương tác, khoảng 10 là sửa lỗi runbook (§4 mục 5–8 của window) |
| 8. Teardown giữ evidence | thứ tự teardown | export 08:50:28Z → teardown từ 08:51:23Z; controller, Kyverno (8 webhook mồ côi, xoá theo label), Argo CD, destroy; `inventory.sh` `RESULT: CLEAN` 09:56:12Z; đếm trực tiếp theo tag đều 0 | **đạt**; inventory trễ 03/12 |

## 4. Ba nguồn chi phí (D4, D5; contract `COST_MEASUREMENT.md` §6)

OpenCost tính từ export: giá node theo giờ × khoảng node có trong series (bước 30 s). Computed lấy từ `cost_calc.py`.

| Node (pseudonym) | Capacity | Computed (compute) | OpenCost | Chênh | Nguyên nhân đã đăng ký |
|---|---|---|---|---|---|
| smoke `node-2ffb4742` | Spot, 426 s tính tiền | 0,005041 (giá Spot 0,0426) | 0,010400 (giá 0,095996, 390 s) | OpenCost ≈ 2,06 × | **C2 xác nhận**: series `opencost_node_is_spot` = 1 nhưng OpenCost vẫn dùng giá On-Demand. Thêm **C1**: series có 390 s, EC2 tính 426 s |
| baseline `node-a330f37c` | On-Demand, 3.262 s tính tiền | 0,086987 | 0,085596 (3.210 s) | −1,6 % | **C1** (node vào Kubernetes trễ hơn lúc EC2 launch) |
| AWS Bills | — | — | — | không tách được | Bills tháng 12 chỉ có tổng theo dịch vụ, gồm cả các window P8 (mục 7); dung sai D5 không áp được |

Volume gp3 nằm trong computed (0,000254 smoke; 0,001949 baseline: 20 GB × 3.262 s × 0,08 ÷ (31 × 86.400) = 0,0019486…, làm tròn 6 chữ số theo calculator; sửa theo Codex vòng 1) và không có trong OpenCost node cost.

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

Yêu cầu và nguyên văn kết luận: [`P7_CODEX_REVIEW_REQUEST_20261202.md`](P7_CODEX_REVIEW_REQUEST_20261202.md). Phạm vi: bản audit này, code đổi trong và sau window (#115–#118), và câu hỏi "có claim nào vượt quá dữ liệu đã lưu không".

| Vòng | Revision | Kết quả | Xử lý |
|---|---|---|---|
| 1 (02/12) | `main` `130ec04` | **REQUEST CHANGES**: 1 MEDIUM, 1 LOW. Không thấy false PASS; chi phí tính lại khớp; 19/19 hash khớp; không thấy rò rỉ trong dataset đã commit | MEDIUM: `export_redact.py` bỏ qua mọi key tên `value`/`values`, kể cả nhãn metric. Sửa: chỉ miễn khi giá trị có hình dạng mẫu số (`[thời điểm, "số"]`), trong cả `walk()`, `leaks()`, `rescrub()`; 3 test mới (fail khi bỏ bản sửa), gồm test export → rescrub. Quét lại 237 bản ghi đã commit: 0 nhãn như vậy, 0 rò rỉ. LOW: volume baseline 0,001949 (mục 4) |
| 2 (02/12) | `main` `0e13e90` | **REQUEST CHANGES**: 2 MEDIUM, không làm sai số P7 đã commit. Redaction vòng 1: đóng. Tính lại khớp: node 0,6036049108 − allocation 0,21896 = idle 0,38464 USD; window 1,435160 USD; hạng mục thiếu là `NOT_COMPUTED`, Bills `PENDING`. Không thấy claim vượt evidence, không thấy identifier | MEDIUM 1: M4 suy ownership từ tên ReplicaSet. Sửa: đọc thêm ReplicaSet, kiểm chuỗi controller thật bằng namespace/kind/tên/UID; 2 test mới. MEDIUM 2: thiếu `totalCost` bị coi là 0 (idle 100 %). Sửa: thiếu hoặc sai kiểu thì `Refused` (rc 4), số 0 khai báo rõ vẫn nhận; 3 test mới, export thật vẫn ra 0,38464 USD. 48 test OK |
| 3 (02/12) | PR #123 `5c8c5f9` | **APPROVE**: M4 và idle đều closed; không finding mới; 48 test OK, thêm 18 ca âm M4 và 13 ca dữ liệu chi phí lỗi đều bị chặn | — |

Codex vòng 1 đọc `main` `130ec04`, trước PR #122; vòng 2 review PR #122 trên `main` `0e13e90`. Vòng 3 review hai bản sửa vòng 2 tại `5c8c5f9`; các commit sau đó trên PR #123 chỉ đổi văn bản evidence. Codex chỉ kiểm cục bộ: phần chạy trên cluster thật (M1–M6, `includeIdle=true`) và đối chiếu Bills chưa được review.

## 7. Inventory trễ và billing

**Cập nhật 10/12: xong** (review độc lập P8-T5, M4).

- Inventory trễ: `inventory.sh` 03/12 08:19Z `RESULT: CLEAN`, các dòng P8 bằng 0 (`docs/evidence/p8/P8-T2_LOCAL_20261202.md` §6, cổng T-30 diễn tập).
- Bills: owner đọc Bills tháng 12 ngày 08/12 (19,02 USD credits) và 10/12 (21,19 USD credits, trả 0,00). Tháng 12 còn các window P8 05/12, 07/12 và 09/12, nên hiệu hai lần đọc không tách được P7. `billed_*` trong `window/window_input.json` **không đổi**: không có số Bills riêng cho window này. Số của P7 vẫn là 1,435 USD tính được (chưa gồm log).
- Sổ chi phí: `docs/finops/COST_LEDGER.md` §5 (thêm 10/12) có dòng P7 ở dạng ước tính, và ghi rõ dòng "P7 + P8 29/11" là window không diễn ra.
- Đối chiếu D5 cho variable compute: không làm được bằng Bills vì Bills chỉ có EC2 cả tháng; ghi là giới hạn.

Kế hoạch gốc 02/12 (giữ lại làm lịch sử):

- Inventory trễ: owner làm mới MFA, Claude chạy `infra/terraform/scripts/inventory.sh` (chỉ đọc), ghi giờ và kết quả vào đây.
- Bills: owner đọc Bills theo dịch vụ (gross), lần đọc trước là 27/11. Phần của P7 = hiệu hai lần đọc (C7). Trong khoảng này còn có các ngày không có window, nên số là cận trên.
- Sau đó: đặt `billed_*` trong `window/window_input.json` theo số owner đọc, chạy lại `cost_calc.py window`, thêm dòng P7 vào `COST_LEDGER.md` (append; dòng "P7 + P8 29/11" ghi rõ là window không diễn ra), đối chiếu D5 cho variable compute.

## 8. Học và teach-back §7

**Cập nhật 14/12: xong.** Teach-back §7 nằm trong buổi gộp P7–P9: `docs/evidence/p9/P9-T6_TEACHBACK_P7-P9_20261214.md` §3 (câu hỏi, nguyên văn câu trả lời của owner, kết quả) và §6 (ôn lại không gợi ý).

- Câu 1 (giây tính tiền, giá) và câu 2 (OpenCost lệch): đạt khi hỏi lại. Câu 4 (Pod về 0) và câu 5 (một interaction): đạt. Câu 3 trùng câu P9-6 (đạt).
- Câu 6 (baseline công bằng) và câu 7 (khoá profile): lần đầu một phần, buổi ôn lại cùng ngày đạt cả hai.
- Trạng thái: `PRACTICED` + `EXPLAINED` cho phép tính chi phí, allocation OpenCost và phương pháp baseline. Owner chấp nhận khi merge PR #162.
- Micro-lab T1 (hai arm, saving ratio): bỏ qua 02/12, owner làm xong 14/12, mọi số khớp `cost_calc.py` (`P7-T1_MICROLAB_SHEET.md`); không phải điều kiện §8.

Ghi chú 02/12 (giữ lại làm lịch sử):

- Phép tính chi phí: owner tính tay run smoke thật và khớp (02/12), cần hai gợi ý đổi đơn vị (giờ → giây, tháng → giây). Micro-lab hai arm và saving ratio: chưa làm.
- Allocation OpenCost và phương pháp baseline: owner đã chạy baseline, chưa giải thích lại.
- Teach-back §7 (7 câu) chưa làm. Có thể sau 09/12, trước bảo vệ; tới lúc đó P7 cùng lắm là "đạt về kỹ thuật".
- Claude **không** tự nâng trạng thái học.

## 9. Việc còn lại

| Việc | Ai | Khi nào |
|---|---|---|
| ~~Inventory trễ~~ | Claude (owner làm mới MFA) | **xong 03/12** (mục 7) |
| ~~Bills (chỉ đọc)~~ | owner | **xong 08/12 và 10/12** (mục 7) |
| Trạng thái cost allocation tag `Project`, `RunId` (chỉ đọc) | owner | chưa báo lại trong audit này (giới hạn 8) |
| ~~Dòng P7 trong ledger, đối chiếu D5, cập nhật mục 1, 3, 7~~ | Claude | **xong 10/12** (mục 7; D5 không làm được bằng Bills, ghi là giới hạn) |
| ~~`metrics_stack_check.sh` và ghi probe `docs-qa` ở window EKS kế tiếp (kịch bản 1)~~ | Claude | **xong 07/12** (P8-T0) |
| ~~Đối chiếu `window_cost.json` với Bills, thêm dòng P7 vào ledger~~ | Claude | **xong 10/12** (mục 7) |
| ~~Teach-back §7~~ | owner | **xong 14/12** (mục 8) |
| ~~Micro-lab hai arm và saving ratio (không bắt buộc cho §8)~~ | owner | **xong 14/12** (`P7-T1_MICROLAB_SHEET.md`) |
