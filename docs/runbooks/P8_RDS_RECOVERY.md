# P8: khôi phục dữ liệu RDS sau sự cố (DRF-95, DRF-96, SPEC-P8 P8-T3)

> **TL;DR**
> - **Để làm gì:** chứng minh dữ liệu bị xoá có thể lấy lại từ snapshot, và app tự chuyển sang database mới mà không deploy lại.
> - **Đích đạt:** hai trial `outcome: PASS`, có RTO và RPO đo được; không đặt mục tiêu thời gian (ver3 H6).
> - **Trạng thái:** code và diễn tập local xong. Chưa chạy trên AWS. Window cần bạn duyệt riêng.
> - **Liên quan:** ADR-0011; SPEC-P8 D5–D10; `P8_SG_DRIFT.md` (dựng và dọn cluster); evidence `docs/evidence/p8/P8-T3_LOCAL_20261203.md`.

Ví von: restore là **chuyển nhà**. Đồ đạc chở từ kho (snapshot), địa chỉ mới ghi vào sổ (secret), người nhà (app) tự đọc lại sổ
5 giây một lần. Để chắc họ đã đến đúng nhà mới, ta để một mảnh giấy có mã (nonce) chỉ ở nhà mới, rồi hỏi họ mã đó.

## 1. Chuẩn bị

Chạy chung cluster với window drift (`P8_SG_DRIFT.md`) hoặc riêng. Ở bước tạo `full.tfplan` và `p8lab.tfplan`, thêm
`-var enable_recovery_lab=true`; ở `plan_assert.sh` của `full.tfplan`, thêm `RECOVERY_WINDOW=1`. Plan bổ sung khi có cả hai lab là
**14 to add** (4 của drift, 10 của recovery). Kiểm quyền IAM:

```bash
cd infra/terraform && LAB=recovery ./scripts/drift_iam_check.sh full.tfplan | tail -1; cd ../..
```

Sau apply (RDS mất khoảng 5–10 phút), kiểm role thật:

```bash
(cd infra/terraform && LAB=recovery ./scripts/drift_iam_check.sh --principal | tail -3)
```

Biến dùng chung:

```bash
export AWS_PROFILE=zdr-tf AWS_REGION=us-east-1 RUN_ID=P8-L3-<ngày>-01 EXPIRES_AT=<giờ kết thúc cứng, ...Z>
```

Dựng app và database nguồn:

```bash
bash infra/p8-window/recovery-lab.sh apps
```

**Phải thấy:** `workloads applied`, một dòng JSON `init`, rồi `source database prepared`.

## 2. Một trial (bạn chạy, vì script hỏi bạn hai lần)

Trước trial đầu, bạn dự đoán RPO: snapshot chụp lúc A, mất dữ liệu lúc B, vậy mất khoảng bao nhiêu giây dữ liệu?

MFA phải còn ít nhất 50 phút. Chạy trong terminal của bạn:

```bash
T="zdr-h6-$(date -u +%Y%m%dT%H%M%SZ)-001"; echo "$T"; bash experiments/recovery/recover.sh trial "$T"
```

| Bước | Chờ khoảng | Bạn làm gì |
|---|---|---|
| Tạo lại bảng, ghi sentinel, chụp snapshot | 5 phút | chờ |
| **Duyệt 1:** xoá bảng trên DB nguồn | | gõ `incident <T>` |
| Restore sang DB mới, kiểm cấu hình | 10–20 phút | chờ |
| **Duyệt 2:** trỏ app sang DB mới | | gõ `switch <T>` |
| App báo nonce, kiểm checksum | dưới 1 phút | đọc kết quả |

**Phải thấy:** dòng cuối có `"outcome": "PASS"`, `rto_s`, `rpo_s`. `approval_wait_in_rto_s` là thời gian chờ bạn gõ duyệt 2; nó nằm trong RTO
và được ghi riêng.

Dọn trước trial sau (xoá DB và snapshot của trial, trỏ app về nguồn):

```bash
bash experiments/recovery/recover.sh cleanup "$T"
```

## 3. Các ca phải bị chặn

```bash
bash experiments/recovery/recover.sh negative "$T"
```

**Phải thấy ba dòng `ok`:** IAM từ chối xoá và chụp DB chung của RAG; script từ chối tên DB đó.

Ca hỏng có chủ ý: restore với security group mặc định. Script phải dừng ở bước kiểm cấu hình, trước khi đổi secret. Sau đó chạy `cleanup`.

```bash
T="zdr-h6-$(date -u +%Y%m%dT%H%M%SZ)-003"; WRONG_SG=1 bash experiments/recovery/recover.sh trial "$T"
```

## 4. Dọn

```bash
bash infra/p8-window/recovery-lab.sh teardown
```

Rồi dọn cluster theo `P8_SG_DRIFT.md` F, thêm `-var enable_recovery_lab=true` vào `terraform plan -destroy`. `inventory.sh` phải `CLEAN`,
gồm `rds_instances`, `rds_snapshots_manual`, `secrets` và `p8_iam_roles` bằng 0.

## 5. Điều kiện dừng

| Tình huống | Làm gì |
|---|---|
| `refused` hoặc `REFUSED` | Không lách. Đọc `recovery-lab.sh status`, báo Claude |
| Restore quá 60 phút | Script tự dừng; chạy `cleanup` |
| Có từ hai DB recovery restore trở lên, hoặc DB chung của RAG thay đổi | Dừng window, ghi là sự cố |
| MFA hết hạn giữa trial | Làm mới MFA rồi `cleanup`; trial đó là FAIL, không chạy tiếp từ giữa |

## 6. Chi phí

Mỗi DB `db.t4g.micro` khoảng 0,02 USD/giờ (đọc lại giá ở cổng). Hai DB trong ba giờ dưới 0,2 USD; phần chính là cluster.

## Tự thử (không cần AWS)

Ba PostgreSQL thật trong Docker, AWS giả, khoảng 5 phút:

```bash
bash experiments/recovery/rehearsal.sh
```

Đoán trước: sau khi bảng bị xoá, `/readyz` của app trả gì, và vì sao app không tự tạo lại bảng?

## Undo

- Trial: `recover.sh cleanup <T>`. Window: mục 4 và `inventory.sh` `CLEAN`.
- Code: `git revert`; `enable_recovery_lab` mặc định `false`, và sandbox của tenant không bật `RECOVERY_APP`.
