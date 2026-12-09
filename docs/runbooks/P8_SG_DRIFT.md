# P8 window 03/12: P8-T0, drift spike và drift lab (DRF-93, SPEC-P8 P8-T0, P8-T1 C, P8-T2 C)

> **TL;DR**
> - **Để làm gì:** window đầu tiên của P8 (`P8-L3-20261203-01`, SPEC-P8 D17), gồm bốn việc theo thứ tự:
>   1. P8-T0: đọc lại metrics stack P7 và probe hai sandbox `docs-qa`, trước mọi thay đổi P8;
>   2. dựng drift lab: hai IAM role, provider `provider-aws-ec2`, một SG lab với một rule khai báo;
>   3. spike M1, M2, M3: bạn dự đoán trước, rồi đo provider sửa gì và mất bao lâu;
>   4. **điểm dừng:** bạn duyệt EXPERIMENT_PLAN (a)–(b). Chỉ sau câu duyệt mới chạy P8-T2 C (5 dry trial và test âm). Không duyệt thì dọn.
> - **Trạng thái:** script và test offline xong (PR DRF-93). Window **chưa được duyệt**. Duyệt hợp đồng không phải là duyệt window.
> - **Chi phí:** ước tính ≈ 2,3 USD, đề xuất trần 3 USD (nằm trong trần 8 USD của cả P8, D16). Xem §7.
> - **Liên quan:** SPEC-P8 P8-T0, P8-T1 C, P8-T2, D1–D4, D16, D17; ADR-0010; EXPERIMENT_PLAN §6 (H4), §15.1.
>   Runbook nền: `P7_L3_WINDOW.md` (B, F), `P6_L3_WINDOW.md` (§4, §5 F, §6), `P4_RAG_SANDBOX.md` (E, probe).

Ví von: SG lab là một **cửa có danh sách khách**. Git ghi "chỉ khách A được vào cổng 5432". Bảo vệ (provider) đi tuần mỗi 60 s
(`--poll=1m`). Kẻ phá (injector, một role riêng) làm một trong ba việc: thêm khách lạ (M1), xoá tên khách A (M2), sửa tên
khách A (M3). Spike xem bảo vệ phát hiện được việc nào, sửa được việc nào, và có sửa đi sửa lại không. Vì sao M1 có thể
không được sửa: ADR-0010 và P8-T1 C.

## 1. Đơn xin duyệt

Không ghi account ID, ARN, IP, ID của VPC, SG hay rule, endpoint, tên node vào đây, vào chat hay vào Linear.

```
WINDOW REQUEST — P8 window 03/12
RunId:             P8-L3-20261203-01
Bắt đầu:           2026-12-03 HH:MM Asia/Saigon (UTC+7) = HH−7:MM Z   ← bạn chọn
Kết thúc cứng:     bắt đầu + 5 giờ; tag ExpiresAt = giờ này, dạng UTC ...Z
Freeze-new-create: kết thúc cứng − 1,5 giờ (sau giờ này không dựng lab, không bắt đầu trial mới)
Teardown owner:    HoangLV, có mặt suốt window, máy cắm điện, không di chuyển lúc dọn (P7 evidence mục 13)
Người chạy:        Claude (dựng, P8-T0, lab, quan sát, dọn); bạn dự đoán spike và duyệt (a)–(b)
Git revision:      main = <điền ở cổng>; không sửa code trong window
Plan 1 (B):        base.tfplan, 96 to add (như window P7); shape 265b5721c124…b7
Plan đầy đủ:       full.tfplan, 100 to add (96 + 4 của lab); shape 4c541dd79fa3…8a. Chỉ để đối chiếu, không apply
Plan 2 (L):        p8lab.tfplan, 4 to add (2 role, 2 inline policy), 0 change, 0 destroy
Ước tính:          ≈ 0,45 USD/giờ × 5 giờ ≈ 2,3 USD (SG và IAM không tính tiền)
Trần window:       3 USD gross cho window này và mọi lần thử lại
P8 đã tiêu:        0 (mọi việc P8 trước đó chạy local)
Owner duyệt:       "Duyệt window P8-L3-20261203-01, trần 3 USD" (gõ trong chat)
```

Câu duyệt này **không** bao gồm (a)–(b): (a)–(b) là câu duyệt riêng ở điểm dừng §4 S5.

## 2. Việc trước window (Claude, không AWS)

| # | Việc | Xong khi |
|---|---|---|
| 1 | PR DRF-93 (module, manifest, script, runbook này) merge vào main | merge trước cổng |
| 2 | Offline: `tests/experiments/drift_scripts_offline.sh`, `drift_iam_offline.sh`, `check.sh`, `check_guards.sh`, `plan_assert_guards.sh`, `terraform test` | tất cả PASS ở commit của main |
| 3 | Bạn ghi dự đoán M1–M3 vào bảng §4 S1 (gõ trong chat; Claude chép nguyên văn vào evidence) | trước S2 |

## 3. Cổng T−30 (chỉ đọc, có MFA)

Làm y `P7_L3_WINDOW.md` §3 (tức `P6_L3_WINDOW.md` §4), với `run_id` và `expires_at` của đơn này. Kiểm thêm:

| Kiểm | Phải thấy |
|---|---|
| `bash gitops/check.sh` ở commit main | `RESULT: PASS` (gồm luật 25: drift-lab) |
| Hai plan của mục dưới | base 96, full 100; `plan_assert.sh` PASS cả hai; shape khớp đơn |
| `inventory.sh` | `RESULT: CLEAN`, dòng `p8_lab_security_groups 0`, `p8_iam_roles 0` |

Sửa `run_id`, `expires_at` và IP máy trong `run.tfvars` (`P2_L3_WINDOW.md` C bước 2–3), rồi tạo hai plan. `full.tfplan` là
mốc để bước L chứng minh plan 2 chỉ thêm đúng phần lab đã duyệt:

```bash
cd infra/terraform && terraform init -backend-config=backend.hcl -lockfile=readonly -input=false | tail -1
```
```bash
terraform plan -var-file=run.tfvars -var bootstrap_cluster_admin=true -input=false -out=base.tfplan | tail -3
```
```bash
terraform plan -var-file=run.tfvars -var bootstrap_cluster_admin=true -var enable_drift_lab=true -input=false -out=full.tfplan | tail -3
```
```bash
ADMIN_WINDOW=1 P4_WINDOW=1 P5_WINDOW=1 P6_WINDOW=1 ./scripts/plan_assert.sh base.tfplan | tail -1; ADMIN_WINDOW=1 P4_WINDOW=1 P5_WINDOW=1 P6_WINDOW=1 P8_WINDOW=1 ./scripts/plan_assert.sh full.tfplan | tail -1
```
```bash
./scripts/plan_fingerprint.sh base.tfplan; ./scripts/plan_fingerprint.sh full.tfplan; ./scripts/drift_iam_check.sh full.tfplan | tail -1; cd ../..
```

**Phải thấy:** ba dòng `RESULT: PASS`; hai shape khớp đơn. Đã chạy thử với plan thật 03/12 (evidence P8-T2 §6).

## 4. Luồng window

```
B  Dựng (1 g)          như P7 §4 B bước 1–3; enable_drift_lab vẫn false
T0 P8-T0 (30 ph)       metrics_stack_check M1–M6 + probe docs-qa ×2, trước mọi thay đổi P8
L  Lab (30 ph)         plan 2 (+ drift lab) → IAM check → apps → status Ready
S  Spike (45 ph)       dự đoán → M1, M2, M3 (mỗi cái: observe + mutate) → CloudTrail → điểm dừng (a)–(b)
C  P8-T2 C (1 g)       chỉ khi đã duyệt (a)–(b): 5 dry trial + (tuỳ ADR) 1 trial M1 + test âm
F  Dọn (1 g)           drift-lab.sh teardown → dọn như P7 F (destroy có cả drift lab) → inventory CLEAN
```

**Giữ máy thức và cắm điện suốt window**, nhất là trong F. Làm mới MFA: bạn chạy
`rm -f ~/.aws/cli/cache/*.json` rồi `zdr-bootstrap`, **chỉ khi Claude báo không còn lệnh nào đang chạy**. Trước S và
trước `terraform destroy`, làm mới nếu phiên còn dưới 30 phút.

Biến dùng chung (mọi đoạn bash bên dưới giả định đã chạy):

```bash
export AWS_PROFILE=zdr-tf AWS_REGION=us-east-1 RUN_ID=P8-L3-20261203-01 EXPIRES_AT=<giờ kết thúc cứng, ...Z>
D="$HOME/zdr-p8-raw/$RUN_ID"; mkdir -p "$D"; echo raw-dir-ok
```

`$D` nằm ngoài repo. Không commit gì trong `$D`. Evidence chỉ chép alias, giờ UTC, hành động và kết quả.

### B. Dựng

Làm `P7_L3_WINDOW.md` §4 B, bước 1 tới 3, với `RUN_ID` ở trên: `window.sh` của P4 và P6 nhận `P8-L3-*` từ PR DRF-93.
Apply đúng `base.tfplan` của cổng. Ngay sau apply, tạo lại context `zdr-eks`: context cũ trên máy trỏ vào cluster đã xoá.

```bash
aws eks update-kubeconfig --name zero-drift --region us-east-1 --alias zdr-eks >/dev/null && kubectl --context zdr-eks get nodes --no-headers | wc -l
```

**Phải thấy:** `2` node; mọi app platform `Synced Healthy`, gồm `zdr-prometheus`, `zdr-opencost`; hai sandbox `docs-qa` `ACTIVE`.
Chưa áp dụng gì của P8.

### T0. P8-T0: SPEC-P7 kịch bản 1 trên EKS

1. Kiểm metrics stack:
   ```bash
   bash experiments/lib/metrics_stack_check.sh --context zdr-eks | tee "$D/p8-t0-metrics-stack-check.txt"
   ```
   **Phải thấy:** sáu dòng `PASS M1`…`M6` và `RESULT: PASS`.
2. Probe hai sandbox:
   ```bash
   bash infra/p4-window/window.sh probe sandbox tenant-a docs-qa | tee "$D/p8-t0-probe-tenant-a.txt"
   ```
   ```bash
   bash infra/p4-window/window.sh probe sandbox tenant-b docs-qa | tee "$D/p8-t0-probe-tenant-b.txt"
   ```
   **Phải thấy:** cả hai `RESULT: PASS`.
3. Kịch bản 2 của P7 (không phải điều kiện của T0): `export_metrics.sh` một lần với `includeIdle=true`, như `P7_L3_WINDOW.md` X.

Một trong ba kiểm FAIL: ghi lại, **không** sửa trong window. Vẫn được sang L, vì drift lab không phụ thuộc metrics stack.
P8-T0 khi đó chuyển sang window sau.

### L. Dựng drift lab

1. Plan 2: chỉ thêm drift lab. Hai `-var` phải giống `full.tfplan`; thiếu `bootstrap_cluster_admin=true` thì plan đòi xoá quyền admin:
   ```bash
   cd infra/terraform && terraform plan -var-file=run.tfvars -var bootstrap_cluster_admin=true -var enable_drift_lab=true -input=false -out=p8lab.tfplan | tail -3
   ```
   **Phải thấy:** `Plan: 4 to add, 0 to change, 0 to destroy.` Khác thì dừng, không apply.
2. Cổng cho plan bổ sung là `retry_plan_check.sh` (`P6_L3_WINDOW.md` §6 H8), không phải `plan_assert.sh`:
   ```bash
   ./scripts/retry_plan_check.sh full.tfplan p8lab.tfplan | tail -6
   ```
   **Phải thấy:** bốn dòng `PASS … value equals the full plan` và `RESULT: PASS`.
3. Apply đúng plan đó:
   ```bash
   terraform apply -input=false p8lab.tfplan | tail -3; cd ../..
   ```
4. Mô phỏng IAM trên role thật, gồm trust:
   ```bash
   (cd infra/terraform && ./scripts/drift_iam_check.sh --principal)
   ```
5. Hai Application. Script đọc ARN và VPC ID vào biến, rồi đưa thẳng vào `kubectl`; không in, không ghi file:
   ```bash
   bash infra/p8-window/drift-lab.sh apps
   ```
6. Đợi khoảng 3–5 phút (pull package khoảng 285 MB), rồi:
   ```bash
   bash infra/p8-window/drift-lab.sh status
   ```
   **Phải thấy:**
   - hai app `sync=Synced health=Healthy`;
   - `provider: Installed=True Healthy=True`;
   - `poll in pod args: --poll=1m`, role annotation `yes`;
   - `drift-lab: Ready=True Synced=True`, `drift-lab-declared: Ready=True Synced=True`;
   - `lab-tagged groups on AWS: 1`.

   Ghi `provider_poll_interval_s=60` vào evidence (EXPERIMENT_PLAN §15.1 (b)).

### S. Spike M1, M2, M3 (P8-T1 C)

**S1. Bạn dự đoán trước** (gõ trong chat, trước S2; không sửa sau khi thấy kết quả):

| Mutation | Provider có sửa không? | Nếu có: sau khoảng bao lâu? | Có sửa lặp lại không? |
|---|---|---|---|
| M1 thêm rule lạ (tcp 8443 từ `192.168.251.0/24`) | | | |
| M2 xoá rule khai báo | | | |
| M3 sửa nguồn của rule khai báo sang `192.168.252.0/24` | | | |

Gợi ý suy nghĩ: provider quản lý **từng rule** (`SecurityGroupIngressRule`), không quản lý cả danh sách. Nó biết rule lạ tồn tại không?

**S2. Mỗi mutation, lần lượt M1 → M2 → M3**, dùng hai terminal. Trial ID theo EXPERIMENT_PLAN §4.1
(`zdr-h4-<UTC>-<seq>`, `official=false`; evidence ghi đây là spike):

Terminal A (quan sát; bắt đầu trước):
```bash
M=M1; TID="zdr-h4-$(date -u +%Y%m%dT%H%M%SZ)-01"; echo "$TID" > "$D/tid-$M"; bash experiments/drift/observe.sh "$M" --run-id "$TID" --out "$D/$TID" --raw "$D/$TID-raw"
```
Terminal B (khi A đã in dòng `polling every 5s`):
```bash
M=M1; TID="$(cat "$D/tid-$M")"; bash experiments/drift/mutate.sh "$M" --run-id "$TID" --out "$D/$TID"
```

**Phải thấy ở B:** một dòng JSON `outcome: "ok"` với `request_utc` và `response_utc`. A tự dừng khi một trong hai điều xảy ra:
- desired đã giữ đủ 300 s (`--watch`);
- tới `t0` + 600 s + 300 s.

A in kết quả gồm `outcome`, `duration_s`, `detection_source`, `detection_s`, `repeat_corrections`,
và nhịp poll đo thật: `first_poll_after_t0_s` (thường dưới 1–2 s), `poll_gap_median_s` (khoảng 5 s), `poll_gap_max_s`.
Từ DRF-98, observer poll theo lưới đồng hồ cố định 5 s và poll ngay khi mutation trả về. Nếu `poll_gap_max_s` lớn hơn hẳn 5 s,
ghi vào evidence vì độ bất định của phép đo đã rộng hơn một interval.
Từ pilot 09/12 (F5): A in thêm `end_bracket_s`, tức khoảng giữa poll cuối còn lệch và poll đầu đã về desired. Mốc end thật
nằm trong khoảng này, nên đây chính là độ bất định của `duration_s`. A cũng in `poll_call_max_s`, thời gian của lần đọc AWS
chậm nhất, cùng thời gian từng lần đọc ở file `poll-timing-<M>.tsv` trong `--raw`. Dòng `credentials` cho biết cách lấy
credential. `resolved_once` nghĩa là A lấy phiên MFA một lần lúc bắt đầu, không gọi `credential_process` ở mỗi poll; giá trị
này chỉ nằm trong tiến trình của A, không in ra và không ghi file. `profile` nghĩa là không lấy được nên A dùng profile như trước.

Ý nghĩa của `outcome`:
- `CORRECTED`: đã sửa, không lặp;
- `NOT_CORRECTED`: chưa sửa trong thời gian chờ;
- `CORRECTED_AFTER_STOP`: sửa sau mốc dừng 600 s;
- `CORRECTED_THEN_DIVERGED`: sửa xong rồi lệch lại (loop);
- `MUTATION_NOT_OBSERVED`: không poll nào thấy trạng thái đã đổi (provider sửa trước poll đầu sau `t0`). Đây là lỗi của bộ đo,
  không phải của hệ thống: `run_trial.sh` giữ trial, gắn `EXCLUDED` mã `EVIDENCE_PIPELINE_FAILURE` (EXPERIMENT_PLAN §11.2),
  không tính thời gian; chạy một trial bù.
- `READ_FAILED`: có ít nhất một lần poll sau `t0` đọc lỗi, ví dụ MFA hết hạn hoặc mạng rớt. Không biết trạng thái trong lúc đó,
  nên không được coi là `CORRECTED` hay `NOT_CORRECTED`. Xử lý giống `MUTATION_NOT_OBSERVED`: `EXCLUDED`
  `EVIDENCE_PIPELINE_FAILURE`, rồi chạy một trial bù. Review PR #133 H8.

Lặp lại cho M2 (`M=M2`, seq `-02`) rồi M3 (`M=M3`, seq `-03`).

**S3. Trước mutation kế tiếp, nhóm SG phải về đúng desired.** Nếu A báo `NOT_CORRECTED` (dự kiến với M1) thì dọn bằng injector:
```bash
bash experiments/drift/mutate.sh undo --run-id "$(cat "$D/tid-M1")" --out "$D/$(cat "$D/tid-M1")"
```
**Phải thấy:** `outcome: "ok"` (hoặc `nothing-to-undo`). Sau đó `drift-lab.sh status` cho `drift-lab-declared: Ready=True Synced=True`.
Nếu M2 hoặc M3 không được sửa sau 600 s, thì chính provider không tạo lại rule: dừng spike, ghi lại, sang S5.

**S4. CloudTrail** (đợi khoảng 15 phút sau M3, vì CloudTrail trễ). File thô ở `$D`; chỉ bảng tóm tắt được đi vào evidence:
```bash
S0="<giờ UTC trước M1, ...Z>"; for ev in AuthorizeSecurityGroupIngress RevokeSecurityGroupIngress ModifySecurityGroupRules CreateSecurityGroup; do timeout 60 aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventName,AttributeValue=$ev --start-time "$S0" --output json </dev/null > "$D/cloudtrail-$ev.json" 2>/dev/null || echo "READ_FAILED $ev"; done
```
```bash
for f in "$D"/cloudtrail-*.json; do jq -r '.Events[].CloudTrailEvent | fromjson | [.eventTime, .eventName, (.userIdentity.sessionContext.sessionIssuer.userName // "other"), (.errorCode // "ok")] | @tsv' < "$f"; done | tr -d '\r' | sort | tee "$D/cloudtrail-summary.tsv"
```
**Phải thấy:** mutation do `zero-drift-p8-drift-injector` gọi; mọi lần sửa do `zero-drift-p8-crossplane-ec2` gọi. Bảng chỉ có giờ, tên event, tên role và mã lỗi, không có ID.

**S5. ĐIỂM DỪNG: (a)–(b).** Claude viết từ kết quả spike:
- EXPERIMENT_PLAN §15.1 (a): mutation H4 được đăng ký và end event của nó. Luật chọn: ai sở hữu việc sửa, không chọn theo nhanh chậm;
- §15.1 (b): giá trị `--poll`;
- đề xuất trạng thái ADR-0010.

Bạn đọc rồi trả lời một trong hai:
- `Duyệt (a)–(b): H4 = <M2|M3>, poll 60 s`, thì sang C;
- không duyệt hoặc chưa chắc, thì **bỏ C**, sang F. P8-T2 C dời sang window sau (SPEC-P8 P8-T1 D).

Không có câu duyệt thì không chạy dry trial nào. Claude không tự suy ra câu duyệt.

### C. P8-T2 C (chỉ sau câu duyệt ở S5)

1. **5 dry trial** của mutation đã đăng ký, tuần tự. Mỗi trial như S2 với seq `-04`…`-08`. Trial sau chỉ bắt đầu khi trial
   trước đã kết thúc (A tự dừng) và `drift-lab.sh status` cho cả hai đối tượng `Ready=True Synced=True`. Thời gian chỉ là smoke.
2. **Một trial M1**, chỉ khi ADR giữ M1 làm phát hiện có ghi lại: như S2 với seq `-09`, rồi `undo` như S3.
3. **Test âm:** injector thử M1 lên **SG của cluster EKS**, với `--dry-run` (không đổi gì dù IAM sai):
   ```bash
   bash experiments/drift/mutate.sh negative --run-id "zdr-h4-$(date -u +%Y%m%dT%H%M%SZ)-10" --out "$D/negative"
   ```
   **Phải thấy:** `outcome: "denied"`, `error_code: "UnauthorizedOperation"`. Ra `NOT_DENIED:DryRunOperation` nghĩa là role
   quá rộng: dừng, ghi thành lỗi bảo mật, dọn. Không sửa IAM trong window.

### F. Dọn

**Từ 08/12, cả mục F chạy bằng một lệnh:** `bash infra/p8-window/down.sh`, xem `P8_WINDOW_TEARDOWN.md`. Các bước dưới đây là
những gì script làm, giữ lại để đọc hiểu và để chạy tay khi cần.

1. Xoá lab trước khi xoá provider, rồi đợi SG biến mất trên AWS:
   ```bash
   bash infra/p8-window/drift-lab.sh teardown
   ```
   **Phải thấy:** `lab group gone on AWS`, rồi `provider app deleted`. Nếu báo còn SG sau 10 phút: giữ provider, chạy `status`, báo
   Claude. Không xoá SG bằng tay khi chưa đọc tình trạng.

   SPEC-P8 P8-T2 C ghi "xoá lab qua Git". Ở đây Application lab chỉ tồn tại trong window (render từ template), nên xoá
   Application (Argo CD xoá theo finalizer) là cách tương đương. Evidence ghi rõ điểm lệch này.
2. Làm `P7_L3_WINDOW.md` §4 F đủ các bước. Lệnh `terraform plan -destroy` thêm `-var bootstrap_cluster_admin=true -var enable_drift_lab=true`, để plan gồm
   cả hai role P8.
3. `inventory.sh` phải ra `RESULT: CLEAN`, gồm `p8_lab_security_groups 0` và `p8_iam_roles 0`. Inventory trễ vào ngày hôm sau.

## 5. Sau window

| Khi | Việc | Ai |
|---|---|---|
| ngay | Evidence `docs/evidence/p8/P8-T0_EKS_20261203.md`, `P8-T1_DRIFT_SPIKE_20261203.md` (dự đoán, kết quả M1–M3, CloudTrail tóm tắt), `P8-T2_DRIFT_LAB_20261203.md` nếu có C | Claude |
| ngay | Cập nhật SPEC-P8 (tick T0, C, T2 C), VERSION_MATRIX (provider `RUNTIME_VERIFIED` nếu đúng), Linear | Claude |
| ngày hôm sau | Inventory trễ; Bills theo ngày | bạn đọc, Claude ghi |

## 6. Điều kiện dừng

Áp dụng `P6_L3_WINDOW.md` §6 và `P7_L3_WINDOW.md` §6. P8 thêm:

| # | Tình huống | Làm gì |
|---|---|---|
| D1 | `mutate.sh` từ chối (`refused: ...`) | Không lách. Đọc `status`; thường là lab chưa Ready hoặc còn rule lạ (chạy `undo`) |
| D2 | Provider sửa hoặc xoá một SG **không** có tag lab, hoặc CloudTrail thấy role P8 gọi lên SG khác | Dừng ngay, `drift-lab.sh teardown`, ghi là lỗi bảo mật |
| D3 | Test âm ra `NOT_DENIED` | Như D2 |
| D4 | `CORRECTED_THEN_DIVERGED` lặp nhiều lần (loop) | Ghi lại đủ một lần quan sát, rồi teardown lab; không thử lại trong window |
| D5 | Pod provider làm node system thiếu chỗ (Pod platform `Pending`) | `drift-lab.sh teardown`; platform quan trọng hơn spike |
| D6 | Ước tính gross chạm 3 USD, hoặc tới freeze-new-create | Không bắt đầu trial mới; sang F |

## 7. Chi phí

| Khoản | USD/giờ | Nguồn |
|---|---|---|
| Stack như P7 (EKS, 2 node system, RDS, IPv4, EBS) | ≈ 0,45 | `P7_L3_WINDOW.md` §7; đọc lại giá ở cổng |
| Provider `provider-aws-ec2` | 0 thêm | chạy trên node system có sẵn |
| SG lab, rule, IAM role | 0 | không tính tiền |
| API EC2 và CloudTrail lookup | 0 | management events, trong free tier |
| **Tổng** | 5 giờ × 0,45 ≈ **2,3 USD** | dưới trần đề xuất 3 USD; P8 cộng dồn ≤ 8 USD (D16) |

## Tự thử (không cần AWS)

Stub `aws` và `kubectl` giả một SG lab và một "provider" sửa lại sau 8 s. Toàn bộ M1, M2, M3, `undo`, `negative` và các
ca từ chối chạy offline trong khoảng 3 phút; stub không thể chạm AWS thật (profile giả, config rỗng):

```bash
bash tests/experiments/drift_scripts_offline.sh
```

Đoán trước: trong stub, M1 ra `CORRECTED`. Trên EKS có chắc vậy không? Vì sao stub không chứng minh được điều đó?
(Gợi ý: stub sửa mọi thứ; provider thật chỉ biết các rule nó tạo ra.)

## Undo

- Window: bước F và `inventory.sh` `RESULT: CLEAN`.
- Nếu `drift-lab.sh teardown` không xoá được SG: provider vẫn chạy; xoá app lab bằng `kubectl --context zdr-eks -n argocd
  delete application zdr-drift-lab`, đọc `status`, rồi mới tính tới xoá SG theo tag (cần bạn duyệt).
- PR DRF-93: `git revert` commit; `enable_drift_lab` mặc định `false` nên revert không đổi gì trên AWS khi không có window.

## Tự kiểm (trước window)

1. Vì sao `observe.sh` phải chạy **trước** `mutate.sh`, và `t0` lấy từ `request_utc` hay `response_utc`?
2. Nếu M1 ra `NOT_CORRECTED`, đó là lỗi của script, của IAM hay một phát hiện về provider? Dựa vào đâu để nói vậy?
