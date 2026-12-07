---
id: ADR-0010
title: P8 cơ chế drift Security Group — provider, mutation, poll, ownership
status: ACCEPTED
date: 2026-12-02
decision_source: SPEC-P8 D1–D4 (owner duyệt 02/12, "Duyệt tất cả"); P8-T1 B evidence `docs/evidence/p8/P8-T1_PINS_20261202.md`
authority: DOCUMENTATION_ONLY_NO_AWS
closes: SYSTEM_DESIGN "Crossplane management/deletion policy" cho đường EC2 (khi ACCEPTED)
---

# Context and authority

Ver3 §6.6 và §9.3 yêu cầu một Security Group (SG) do Crossplane quản lý bị đổi ngoài Git, controller
phát hiện và đưa về desired state, có mốc thời gian (H4: remediation `p95 <= 120 s`, 20 trial,
EXPERIMENT_PLAN §3). Mutation gốc của §9.3 là **thêm một rule lạ** (M1).

P8-T1 B đọc CRD trong chính package `provider-aws-ec2` `v2.8.1` (pin bằng digest, VERSION_MATRIX §12):

- `SecurityGroup.spec.forProvider` **không có** `ingress`/`egress`. Group chỉ **báo cáo** danh sách
  rule trong `status.atProvider.ingress`, không khai báo được.
- Mỗi rule khai báo là một managed resource riêng (`SecurityGroupIngressRule`, có `tags` và
  `securityGroupRuleId`).
- Không có kind "exclusive rules" riêng. Kind duy nhất khai báo rule inline là `DefaultSecurityGroup`,
  và nó chỉ quản lý được **SG mặc định của một VPC**.
- Phát hiện drift chạy theo poll: `--poll` mặc định `10m`, jitter 5 % cố định (S4).

Ví von: `SecurityGroup` giống **sổ hộ khẩu chỉ ghi chủ hộ**. Danh sách người ở (rule) thì nhà nước
"thấy" khi đi kiểm tra (status), nhưng sổ không ghi ai được phép ở. Nên khi có người lạ dọn vào (M1),
không có dòng nào trong sổ nói "người này không được ở". Ngược lại, một người **có tên trong sổ**
(rule khai báo) mà biến mất (M2) hay đổi thông tin (M3) thì controller có căn cứ để sửa.

ADR này không cấp quyền cài đặt, apply Terraform, đổi IAM hay chạy window AWS nào.

# Decision

## Đã chốt (D2–D4, owner duyệt 02/12)

1. **Ownership (D3).** `provider-aws-ec2` sở hữu đúng **một** lab SG và rule khai báo của nó, giao qua
   Argo CD như platform object (không kro, không golden-path request). Terraform sở hữu provider role và
   injector role. Một resource chỉ có một owner (ADR-0003). Không bao giờ dùng SG của cluster, node hay
   database làm mục tiêu (EXPERIMENT_PLAN §6.1).
2. **API và kind.** Namespaced `ec2.aws.m.upbound.io/v1beta1`. Rule khai báo dùng
   `SecurityGroupIngressRule` (một rule một object, gắn được tag lab). Không có `deletionPolicy`; xoá do
   `managementPolicies` (mặc định `["*"]`) điều khiển, như `Bucket` ở P3.
3. **Lab SG.** Không gắn vào network interface nào. Rule khai báo và rule tiêm đều dùng nguồn private,
   không route ra Internet (SPEC-P8 negative boundary 3).
4. **Injector (D4).** Một IAM role riêng, assume từ phiên của owner, chỉ authorize, revoke và modify trên
   SG có tag lab. Trong CloudTrail, actor này khác hẳn controller.
5. **Đặt poll (D2).** `--poll` đặt qua `DeploymentRuntimeConfig`, container `package-runtime`, mục
   `args`. Giá trị thật được ghi vào mọi run manifest H4 và in cạnh mọi con số H4. Bằng chứng runtime là
   dòng log `poll-interval` lúc provider khởi động (cần `--debug`).

## Chốt sau spike (D1 và giá trị poll, EXPERIMENT_PLAN 0.3.0 (a)–(b), owner duyệt 07/12)

6. **Mutation H4 (D1).** Chọn sau spike P8-T1 C, theo luật đã commit trước spike: **chỉ theo
   ownership của reconcile** (có được sửa không, sửa có sạch không, có lặp không), **không bao giờ theo
   tốc độ**. Nếu M1 không được sửa, ADR này đăng ký M2 hoặc M3 làm mutation H4, ghi thay đổi theo ver3
   §15.2, và báo M1 riêng như một giới hạn có evidence.
   **Kết quả spike 07/12** (window `P8-L3-20261207-01`): M1 `NOT_CORRECTED`; M2 `CORRECTED` 18,2 s
   (tạo lại, mã rule mới); M3 `CORRECTED` 27,1 s (sửa tại chỗ, giữ mã rule); không lần nào lặp.
   **Đăng ký M3** (owner duyệt "Duyệt M3, poll 60 s", khoảng 05:00Z): M2 và M3 cùng đạt luật ownership;
   M3 mô phỏng đúng drift bảo mật (rule có sẵn bị nới nguồn) và được sửa bằng cách kéo chính rule đó
   về giá trị khai báo. M1 là giới hạn: provider chỉ sở hữu các rule đã khai báo, không sở hữu cả
   danh sách rule của SG. Định nghĩa t0 và end event: EXPERIMENT_PLAN §15.1 (a).
7. **Giá trị `--poll`.** **60 s** (`--poll=1m`), owner duyệt 07/12 cùng (a)–(b). Ghi vào mọi manifest
   H4 (`provider_poll_interval_s`).

# Options considered (cho D1)

| # | Phương án | Đánh giá |
|---|---|---|
| A | Giữ provider đã pin; nếu M1 không được sửa thì đăng ký M2/M3, báo M1 là giới hạn | **Đề xuất của SPEC (D1).** Không thêm thành phần; giới hạn là phát hiện thật về công cụ |
| B | Lab SG là **SG mặc định của một VPC chỉ dùng cho lab**, quản lý bằng `DefaultSecurityGroup` (khai báo inline toàn bộ rule) | **Mới từ P8-T1 B, chưa kiểm chứng.** Có thể giữ đúng M1 của §9.3 mà vẫn dùng provider đã pin. Chi phí: thêm một VPC (không subnet, không gateway, không attachment), quyền IAM tạo/xoá VPC đó, và thêm một mutation vào spike. Rủi ro: resource Terraform này "nhận nuôi" SG mặc định; xoá object không xoá được SG mặc định (SG chỉ mất khi VPC mất). Đổi kế hoạch spike đã duyệt. **Owner quyết 02/12 khoảng 15:19Z: không thêm B, giữ A** (lời trả lời "Không, giữ A"). Spike window 03/12 chỉ chạy M1–M3 trên lab SG thường. B chỉ còn là phương án đã cân nhắc, nhắc trong báo cáo nếu M1 không được sửa |
| C | Provider AWS cộng đồng cũ (SG có rule inline) | Package thứ hai lớn hơn nhiều, tương thích chưa kiểm; loại |
| D | Tự viết controller hoặc Kyverno/hook xoá rule lạ | Thêm thành phần không thuộc ver3; loại |

# Consequences

- H4 đo **cơ chế reconcile có ownership**, không đo "mọi thay đổi ngoài Git đều bị xoá". Báo cáo phải nói
  rõ điều này, kể cả khi chọn B.
- Thời gian phát hiện bị chặn dưới bởi poll. Mọi con số H4 phải đi kèm giá trị `--poll`.
- `managementPolicies` là đường xoá duy nhất. Teardown xoá qua Git (P8-T2 C), sau đó inventory phải
  thấy SG đã mất.
- Nếu chọn phương án B, xoá object qua Git **không đủ**, vì SG mặc định chỉ mất khi VPC của nó mất.
  Teardown phải xoá VPC lab, rồi inventory xác nhận cả hai: VPC lab không còn và SG mặc định của nó
  cũng không còn.

# Status and next action

ACCEPTED 07/12, phương án A, trước dry trial đầu tiên của P8-T2 C. Mục 6–7 đã điền từ spike.
Việc tiếp: 5 dry trial M3 và test âm (P8-T2 C), evidence P8-T1/P8-T2.
