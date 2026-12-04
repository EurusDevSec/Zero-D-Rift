---
id: ADR-0011
title: P8 recovery database — owner, incident, mức tự động, đổi secret
status: ACCEPTED
date: 2026-12-02
accepted: 2026-12-03 (owner, chat)
decision_source: SPEC-P8 D5–D9 (owner duyệt 02/12, "Duyệt tất cả"); ADR-0004 mục 6–7; ADR-0008
authority: DOCUMENTATION_ONLY_NO_AWS
closes: VERSION_MATRIX §3 "Recovery RDS owner vẫn chốt ở P8" (khi ACCEPTED)
---

# Context and authority

ADR-0004 tách recovery khỏi shared RDS (mục 6) và chỉ tính recovery thành công khi **cả** checksum dữ
liệu **và** app reconnect đều pass (mục 7). ADR-0008 giao shared RDS cho Terraform. H6 cần 5 trial
recovery, thành công ít nhất 4/5, báo RTO/RPO quan sát được và không đặt mục tiêu hai phút (ver3 H6).

Hai sự thật kỹ thuật định hình quyết định:

- Restore từ snapshot **luôn tạo instance mới** với endpoint mới. Nếu không chỉ định thì instance mới
  dùng SG và parameter group mặc định. Dữ liệu được nạp dần sau khi instance `available` (S3).
- App P4 cố định host từ `DB_HOST` lúc khởi động, và `DROP TABLE` không đóng kết nối (A5). Vì vậy
  không sửa app thì app không bao giờ "theo" sang instance mới.

Ví von: restore giống **chuyển nhà sang địa chỉ mới**, không phải sửa nhà cũ. Đồ đạc (dữ liệu) được
chở từ kho (snapshot). Nhưng người thân (app) chỉ biết địa chỉ cũ ghi trên giấy. Phải đổi địa chỉ trong
sổ (secret), và người thân phải **tự đọc lại sổ** định kỳ. Muốn biết họ đã đến đúng nhà mới, ta để một
mảnh giấy có mã bí mật (nonce) chỉ ở nhà mới, rồi hỏi họ đọc mã đó.

ADR này không cấp quyền apply, đổi IAM hay chạy window AWS nào.

# Decision

1. **Owner (D5).** Terraform sở hữu instance nguồn, SG của nó (5432 chỉ từ node group) và các role.
   Workflow **không bao giờ xoá** instance nguồn. Workflow sở hữu snapshot và instance restore của từng
   trial, xoá chúng khi trial kết thúc và trả secret về instance nguồn. Giữa hai trial, writer tạo lại
   schema trên chính instance nguồn (`terraform apply -replace` chỉ khi instance nguồn đáng ngờ). Không
   dùng Crossplane hay `provider-aws-rds` (VERSION_MATRIX §3, SPEC-P8 negative boundary 11).
2. **Incident (D6).** Phá hỏng logic: `DROP` bảng sentinel và bảng app trên instance nguồn, có xác nhận
   bằng SQL; `t0` là lúc lệnh được xác nhận. Ràng buộc mục tiêu: endpoint chỉ lấy từ kết quả describe của
   instance vừa kiểm tên và tag; kết nối bằng **SQL login chỉ dành cho recovery** (shared DB không có
   login này); ngay trước DDL, trên chính kết nối đó, dòng identity trong DB phải khớp tên instance đã
   kiểm. Instance hỏng được reset, không bị xoá.
3. **Mức tự động (D7).** Một script, **hai lần owner duyệt**: trước incident và trước khi đổi endpoint.
   Báo cáo gọi đúng tên "operator-approved runbook automation", không gọi là tự động hoàn toàn (ver3
   §12.1).
4. **App và cách đổi (D8).** Image P4 chạy với tên `recovery-app`, namespace `zdr-recovery`, role riêng
   và một secret. Workflow chỉ đổi **host** trong secret đó. App đọc host và port từ secret mỗi lần đọc
   lại, đọc lại sau mỗi `SECRET_RELOAD_SECONDS` mà không chờ lỗi, và bỏ kết nối cũ khi host đổi. Health
   response của app trả nonce đọc qua kết nối hiện tại. Nonce chỉ có trên instance restore, và lúc đó
   instance cũ vẫn chạy, nên nonce đúng là **bằng chứng reconnect**. RTO kết thúc ở mốc **muộn nhất**
   trong ba mốc: app healthy, app trả nonce, checksum PASS. Checksum FAIL làm trial FAIL dù đã thấy nonce.
   `SECRET_RELOAD_SECONDS` được ghi cạnh mọi giá trị RTO.
5. **Hình dạng instance (D9).** Giống shared instance của SPEC-P4 D2: PostgreSQL `17.11`,
   `db.t4g.micro`, Single-AZ, 20 GB gp3, mã hoá, private, không automated backup, không deletion
   protection. Restore truyền tường minh subnet group, SG, **parameter group của nguồn**, class, storage
   type, not public và tag. Trước khi đổi secret, workflow kiểm instance restore theo đúng danh sách này.
6. **Sentinel và RPO (D10).** Writer ghi mỗi giây một dòng (sequence, giờ UTC, hash nối chuỗi). Một
   ledger cùng giá trị nằm ngoài DB. Snapshot được chụp, writer chạy tiếp một khoảng cố định rồi mới
   incident. RPO = giờ incident − giờ của dòng cuối có trong bản restore. Verifier kiểm các dòng restore là
   một tiền tố của ledger và chuỗi hash hợp lệ.
7. **Chặn nhầm mục tiêu.** Workflow từ chối shared DB theo tên và theo tag; IAM của operator role chỉ cho
   phép instance và snapshot có tiền tố recovery. Nhánh SQL thì IAM không nhìn thấy, nên mục 2 là lớp chặn
   cho nhánh đó. Có test L2 cho trường hợp tên và tag đúng nhưng endpoint hoặc secret trỏ sang DB khác:
   phải dừng trước `DROP`.

# Options considered

| Chủ đề | Chọn | Không chọn | Vì sao |
|---|---|---|---|
| Owner instance trial | Workflow (script) | Terraform mỗi trial với biến snapshot; `provider-aws-rds` | Mỗi trial tạo instance mới; đưa vào state Terraform nghĩa là apply mỗi trial. RDS provider là package ngoài allowlist |
| Incident | DROP logic | Xoá instance không final snapshot | `t0` chính xác, không chờ xoá instance; là ca thực tế phổ biến |
| Đổi endpoint | Đổi host trong secret | Route 53 hoặc ExternalDNS | Không thêm thành phần; dùng luồng secret của ADR-0008 |
| Duyệt người | Hai prompt | Bỏ prompt sau 5 dry run sạch | Ver3 giữ duyệt người; muốn bỏ thì owner quyết, kèm ADR mới |

# Consequences

- App P4 phải sửa (P8-T3.1) và có unit test cho từng hành vi ở mục 4. Diễn tập kind với hai PostgreSQL
  (cũ vẫn chạy, mới có nonce) chứng minh logic reconnect; nó không chứng minh gì về RDS.
- Thời gian restore của RDS (S7) chưa đo; P8-T3.2 đo. Không đặt mục tiêu RTO hay RPO.
- Mỗi trial phải để lại inventory sạch trước trial sau: không còn **instance restore** và **snapshot**
  của trial đó. Instance nguồn vẫn còn, vì D5 giữ nó để reset. Hết window thì Terraform huỷ instance
  nguồn cùng module, và inventory cuối window phải không còn instance hay snapshot nào có tiền tố
  recovery.

# Status and next action

ACCEPTED 2026-12-03 (owner, trong chat, trước khi bắt đầu P8-T3.1). VERSION_MATRIX §3 dòng
`provider-aws-rds` ghi "Recovery RDS owner: Terraform (nguồn) và workflow (trial), ADR-0011".
