# P8: dọn window bằng một script (`infra/p8-window/down.sh`)

> **TL;DR**
> - **Để làm gì:** dọn sạch một window P8 (lab, app trong cluster, rồi `terraform destroy`, rồi inventory) bằng một lệnh.
>   **Bạn tự chạy được, không cần agent**, kể cả khi Claude hết usage giữa window.
> - **Đích đạt:** dòng cuối có `RESULT: CLEAN`.
> - **Trạng thái:** script đã chạy thật một lần ở window `P8-L3-20261207-01` (07/12: dọn 110 resource, CLEAN lúc 07:53Z).
>   Bản trong repo thêm: nhận `RUN_ID` từ biến môi trường, kiểm MFA và kubectl trước mỗi bước, và ở bước 3 dọn **mọi**
>   request RAG và batch đang bật (bản 07/12 chỉ biết `docs-qa`). Test offline: `bash infra/p8-window/tests/down_offline.sh`
>   (19 ca). Bản này chưa chạy trên AWS.
> - **Liên quan:** `P8_SG_DRIFT.md` F, `P8_RDS_RECOVERY.md` 4, `.agent/memory/cold_memory.md` "Window operations",
>   sự cố quên dọn 05–07/12 (`docs/evidence/p8/P8_L3_WINDOW_20261207.md`).

Ví von: script này là **danh sách tắt điện trước khi rời nhà**, theo đúng thứ tự từ phòng trong ra cửa chính. Mỗi bước kiểm
tra xong mới qua bước sau. Nếu một bước kẹt, nó dừng và in số bước để bạn chạy tiếp từ đó, không phải làm lại từ đầu.

## 1. Khi nào chạy

- Cuối mỗi window P8, trước giờ dừng cứng (`EXPIRES_AT`).
- Bất cứ lúc nào window phải bỏ dở: bạn bận, Claude hết usage, có sự cố. **Không để cluster qua đêm.**

## 2. Chạy

Trước mỗi bước, script đọc hạn MFA trong cache. Thời gian cần = thời gian tối đa của bước + **15 phút biên**, vì khoảng 15
phút trước khi phiên hết hạn, `credential_process` đòi mã MFA mới và mọi lệnh AWS hay kubectl sẽ treo. Không đủ thì script
dừng ngay thay vì treo:

| Bước | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|
| Cần còn (phút) | 25 | 20 | 30 | 30 | 20 | 25 | 35 | 20 |

Vừa làm mới MFA (60 phút) thì đủ để chạy một lèo cả 8 bước. Mở Git Bash ở thư mục repo:

```bash
export RUN_ID=P8-L3-20261207-01            # run ID của window đang dọn (trong window request)
export EXPIRES_AT=2026-12-07T16:00:00Z     # giờ dừng cứng trong window request
bash infra/p8-window/down.sh
```

Mất khoảng 25 phút: phần trong cluster khoảng 10 phút, `terraform destroy` khoảng 13 phút.

| Bước | Làm gì | Dòng phải thấy |
|---|---|---|
| 1 | Xoá drift lab | `lab group gone on AWS`, `provider app deleted` |
| 2 | Xoá recovery lab | không còn trial instance hay snapshot |
| 3 | Đọc danh sách request đang bật, lưu vào `requests.txt`; xoá `zdr-requests`; dọn **từng** request: RAG thì kiểm tra bucket đã mất rồi chạy P4 cleanup, batch thì chạy P6 cleanup (xoá message còn sót, Job và Pod về 0) | `requests: rag=N batch=M`, `ragsandbox: 0  batchtrainingjob: 0  managed: 0  scaledjobs: 0`, một dòng `OK    P4 cleanup …` hoặc `OK    P6 cleanup …` cho mỗi request |
| 4 | Xoá NodePool, đợi node Karpenter về 0 | `nodeclaims: 0  karpenter_instances: 0`, `baseline_instances: 0` |
| 5 | Xoá Kyverno, dọn webhook mồ côi | `webhook kyverno after label delete: 0` (thường có 8 webhook mồ côi; đây là finding G2, bình thường) |
| 6 | Xoá các app còn lại, root, Argo CD | `argocd apps left: 0`, `OK    Argo CD removed` |
| 7 | `terraform plan -destroy` rồi apply | `Plan: 0 to add, 0 to change, N to destroy`, `Apply complete!`, `state: 0` |
| 8 | Inventory | `RESULT: CLEAN` |

Script chỉ in số đếm và dòng OK/STOP, không in ID. Log đầy đủ nằm ở `~/zdr-p8-raw/<RUN_ID>/`: `times.txt`,
`destroy-plan.log`, `destroy.log` và `inventory-down-<giờ UTC>.log` (mỗi lần chạy một file). **Không commit thư mục này.**

## 3. Khi script in `STOP`

Đọc dòng `STOP`, sửa nguyên nhân, rồi chạy tiếp từ bước nó báo:

```bash
bash infra/p8-window/down.sh 7      # ví dụ: chạy tiếp từ bước 7
bash infra/p8-window/down.sh 3 3    # chỉ chạy lại bước 3
```

| Dòng STOP | Làm gì |
|---|---|
| `MFA …s left, need …s` | Làm mới MFA (chỉ khi không còn lệnh nào đang chạy), rồi chạy lại đúng lệnh script in ra |
| `kubectl cannot reach the cluster` | Xem mục 4 |
| `nodeclaims=… karpenter_instances=… after 15 min` | **Không destroy.** Node Karpenter không do Terraform quản lý, destroy lúc này sẽ để lại EC2 chạy mồ côi. Chạy lại bước 4; nếu vẫn kẹt, xem bằng `kubectl get nodeclaims` |
| `bucket of tenant-…/… still present`, `ragsandbox=… batchtrainingjob=… managed=… scaledjobs=… after 10 min` | Crossplane hoặc kro chưa xoá xong. Đợi vài phút rồi chạy lại bước 3. Bước 3 dùng lại danh sách đã lưu, nên không bỏ sót request nào |
| `bucket of …: READ_FAILED` | Đọc bucket lỗi nhưng không phải 404 (ví dụ 403 hoặc mất mạng), nên script không coi là đã mất. Kiểm tra MFA và mạng, rồi chạy lại bước 3 |
| `read RAGSandbox list: READ_FAILED`, `read BatchTrainingJob list: READ_FAILED` | Không đọc được danh sách request, nên script dừng **trước khi xoá** gì. Kiểm tra kubectl (`kubectl --context zdr-eks get ragsandbox -A`) rồi chạy lại bước 3. Nếu lỗi là `does not have a resource type`, tức là kind đó chưa từng được cài trong window, thì viết `requests.txt` bằng tay (xem dưới) |
| `zdr-requests is already gone and no saved list exists` | `zdr-requests` đã bị xoá trước khi script kịp lưu danh sách. Viết `requests.txt` bằng tay (xem dưới), rồi chạy lại bước 3 |
| `unsafe … request name`, `bad line` | Một tên request hoặc tenant không qua kiểm tra. Mở `requests.txt` xem dòng đó. Không sửa tên cho "qua"; hỏi Claude |
| `P4 cleanup …`, `P6 cleanup …` (kèm tên file log) | Đọc file log trong `~/zdr-p8-raw/<RUN_ID>/`. Hay gặp nhất: request vẫn còn trong cluster, nên đợi rồi chạy lại bước 3 |

**Viết `requests.txt` bằng tay.** Đường dẫn là `~/zdr-p8-raw/<RUN_ID>/requests.txt`, mỗi dòng có dạng
`<rag|batch> <tenant> <tên>`. Lấy danh sách từ những file request đã bật trong window: các file nằm ngay trong
`gitops/requests/` (không tính `disabled/`) ở commit của window, cộng với các request batch đã bật theo window request. Ví dụ:

```text
rag tenant-a docs-qa
rag tenant-b docs-qa
batch tenant-a smoke-1
```

Window không bật request nào thì để file chỉ có một dòng `# none`.
| `unexpected plan shape` | Đọc `destroy-plan.log`. Plan chỉ được có `0 to add, 0 to change` |
| `terraform apply destroy rc=…` | Đọc cuối `destroy.log`, chạy lại bước 7 |

## 4. kubectl không vào được

Nguyên nhân thường gặp là IP public của bạn đã đổi, nên EKS chặn kubectl theo allowlist (05–07/12). Có hai cách:

1. **Cách đúng:** cập nhật `endpoint_public_access_cidrs` trong `run.tfvars` theo IP mới, chạy `terraform apply` cho riêng
   thay đổi đó, rồi chạy lại `down.sh` từ bước 1.
2. **Cách nhanh, khi không còn thời gian:** chạy `bash infra/p8-window/down.sh 7`, tức là destroy thẳng.
   Rủi ro: những gì do controller trong cluster tạo trên AWS (node Karpenter, bucket và RDS do Crossplane tạo) không nằm
   trong state Terraform, nên có thể còn lại. Bước 8 (inventory) sẽ bắt được: nếu không ra `CLEAN`, báo Claude ngay và
   ghi các bước bị bỏ vào evidence.

## 5. Kiểm tra

- Dòng cuối có `RESULT: CLEAN`.
- Ngày hôm sau: chạy inventory trễ một lần nữa, rồi đọc Bills. Chạy qua script để có bước kiểm MFA trước (08/12:
  gọi thẳng `inventory.sh` khi MFA đã hết hạn thì bị treo 150 giây mà không ra dòng nào):

  ```bash
  RUN_ID=P8-L3-20261207-01 EXPIRES_AT=2026-12-07T16:00:00Z bash infra/p8-window/down.sh 8 8
  ```

## 6. Hoàn tác

`terraform destroy` không hoàn tác được: muốn có lại cluster thì dựng lại theo `P8_SG_DRIFT.md` (khoảng 30 phút). Dữ liệu
thí nghiệm đã nằm ở `~/zdr-p8-raw/` và trong evidence, nên không mất gì. Bước 1–6 chạy lại nhiều lần cũng an toàn: app nào
đã xoá thì script báo `already gone` rồi đi tiếp.
