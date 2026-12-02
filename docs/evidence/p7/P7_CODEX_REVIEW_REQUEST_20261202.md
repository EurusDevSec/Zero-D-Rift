# P7 — Codex review of the acceptance audit (2026-12-02)

> Requested by Claude for the owner (SPEC-P7 §5 P7-T5 "Codex review of the audit", §8 "an independent review has
> recorded findings and limits"). Scope: where a mistake would give a **false PASS, a cost number presented as more
> than it is, or a leaked identifier**. The owner pastes the prompt below into Codex and copies its verdict,
> verbatim, into §Result. Claude does not write the verdict.

## In scope (and why)

| Part | PR / files | Why it needs a second agent |
|---|---|---|
| Acceptance audit | `docs/evidence/p7/P7_ACCEPTANCE_AUDIT_20261202.md` | Does any status in §1 or §3 claim more than the evidence shows? |
| Window evidence | PR #117, #118 — `docs/evidence/p7/P7-T5.1_L3_WINDOW_20261202.md`, `experiments/runs/P7-L3-20261202-01/` | Are the timeline, cost and baseline numbers backed by the committed run output? |
| Export redaction | PR #118 — `experiments/lib/export_redact.py`, `tests/experiments/test_export_redact.py` | A launch template ID leaked once. Is the new `aws-resource-id` rule complete? Can `--rescrub` change a sample value or a pseudonym? |
| In-window fixes | PR #115 (export over port-forward), PR #116 (collector strips CR) | Merged under window time pressure without review |
| Timeline filter | PR #117 — `experiments/lib/timeline_normalize.py` | Can the window filter drop an event that cost input needs? |

**Out of scope:** PR #119, #120 (owner hand calculation, docs only), runbook text changes in #117 other than the
commands themselves.

## Prompt for Codex

```
Review, read-only, the P7 acceptance audit of Zero-D-Rift. Do not run AWS, kind or terraform.
Read AGENTS.md, .agent/specs/SPEC-P7_COST_OBSERVABILITY_AND_BASELINE.md (§1 negative
boundaries, §4, §8, §9.1 D3-D5) and docs/finops/COST_MEASUREMENT.md (§6 causes) first.

Scope: docs/evidence/p7/P7_ACCEPTANCE_AUDIT_20261202.md, docs/evidence/p7/P7-T5.1_L3_WINDOW_20261202.md,
experiments/runs/P7-L3-20261202-01/, PR #115, #116, #117, #118 (all merged; read on main).

Answer for each, with file:line:
1. False PASS: is any scenario in audit §3 marked "đạt" without committed L3 evidence?
   Is any §8 condition marked met that is not?
2. Cost: recompute audit §4 from experiments/runs/P7-L3-20261202-01 (cost_input.json and
   export/prometheus/opencost_node_*.jsonl). Do the numbers and the cause labels (C1, C2) hold?
   Is any OpenCost or computed number presented as the bill (negative boundary 1)?
3. Redaction: can export_redact.py still let an AWS account id, ARN, IP, instance or resource
   id, endpoint or node name into a committed file? Can --rescrub alter a sample value?
   Scan experiments/runs/P7-L3-20261202-01/ for any such value.
4. Code: does #115 or #116 fail loudly on a read error (no empty output counted as success)?
   Can the #117 window filter drop an EC2 launch or termination that cost_input needs?
5. Limits: is anything missing from audit §5 that a reader of the thesis must know?

Verdict: APPROVE or REQUEST CHANGES, findings ranked HIGH / MEDIUM / LOW.
```

## Result

### Round 1 (2026-12-02, Codex on `main` `130ec04`), verbatim as pasted by the owner

**REQUEST CHANGES** — reviewer: Codex.  
Revision: `130ec04f58f0ba91e3e86347f42d5067c173f84f` trên `main`.

Có **1 MEDIUM cần sửa**, không cần mở lại window.

**Findings**

1. **MEDIUM — [export_redact.py:92](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/export_redact.py:92), cùng dòng 114 và 134:** Bộ che và quét bỏ qua mọi key tên `value`/`values`, kể cả **nhãn trong `metric`**. Fixture qua `main()` ghi nguyên ARN và resource ID trong hai nhãn này, trả `0`; chạy `--rescrub` vẫn giữ chúng.
   
   **Sửa tối thiểu:** chỉ miễn xử lý tại vị trí mẫu số thực sự của bản ghi Prometheus; luôn che/quét nhãn metric trong cả `walk()`, `leaks()` và `rescrub()`. Thêm test xuyên suốt export → rescrub: hai nhãn phải được che hoặc từ chối, còn mẫu số — kể cả số 12 chữ số — giữ nguyên. **Chưa tìm thấy rò rỉ này trong dataset đã commit.**

2. **LOW, không chặn — [audit:73](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/evidence/p7/P7_ACCEPTANCE_AUDIT_20261202.md:73):** Volume baseline ghi `0,001948`; theo quy tắc làm tròn của calculator phải là **`0,001949`**. Sửa số hiển thị này; tổng `0,088935` vẫn đúng.

**Kết quả theo 5 câu hỏi**

1. **False PASS:** Không thấy claim đạt vượt evidence đã commit. Audit giữ kịch bản 1–3 là một phần, 5 chưa có; inventory trễ và learning gate còn mở. [audit:26](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/evidence/p7/P7_ACCEPTANCE_AUDIT_20261202.md:26), [audit:54](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/evidence/p7/P7_ACCEPTANCE_AUDIT_20261202.md:54).

2. **Chi phí:** Tính lại khớp bảng dưới; C2 được dữ liệu Spot/giá hỗ trợ, C1 phù hợp chênh lệch cửa sổ quan sát. Không thấy computed/OpenCost được gọi là hóa đơn; Bills vẫn `PENDING`. [audit:69](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/evidence/p7/P7_ACCEPTANCE_AUDIT_20261202.md:69).

   | | Computed gồm volume | OpenCost |
   |---|---:|---:|
   | Smoke | 0,005295 USD | 0,010400 USD |
   | Baseline batch | 0,088935 USD | 0,085596 USD |

3. **Redaction:** Có lỗ hổng guard ở finding 1. Quét độc lập dữ liệu đã commit không tìm thấy thông tin riêng thuộc các loại yêu cầu; AMI công khai được giữ có chủ đích. **19/19 hash khớp**. Rescrub trên bản sao export không đổi mẫu số. [export_redact.py:130](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/export_redact.py:130).

4. **Code:** Các lệnh đọc có kiểm mã thoát, không thấy lỗi đọc bị đổi thành kết quả rỗng thành công. Filter #117 chỉ giới hạn sự kiện Kubernetes; launch/termination của EC2 giao cửa sổ vẫn được giữ. [export_metrics.sh:107](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/export_metrics.sh:107), [collect_timeline.sh:49](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/collect_timeline.sh:49), [timeline_normalize.py:109](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/timeline_normalize.py:109).

5. **Giới hạn:** Không thấy thiếu giới hạn trọng yếu khác ngoài những gì audit và contract liên kết đã công bố. [audit:77](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/evidence/p7/P7_ACCEPTANCE_AUDIT_20261202.md:77).

**Đã kiểm:** 30 unit test PASS; fixture redaction và EC2 filter; tính lại chi phí; kiểm hash; stub lỗi đọc nhánh proxy. Fixture port-forward bị timeout nên nhánh này chỉ được kiểm mã nguồn.

Không sửa file, không chạy AWS, kind hay Terraform; không xác minh log thô ngoài repo hoặc trạng thái cloud hiện tại.

### Claude's response to round 1 (PR #122)

- MEDIUM: `export_redact.py` now exempts a `value`/`values` key only when its value has the shape of samples
  (`is_samples()`: `[unix time, "number"]`, NaN/Inf allowed), in `walk()`, `leaks()` and `rescrub()`; the unused
  `SKIP_SCAN_KEYS` is gone. Three new tests (all fail on the old code): labels named `value`/`values` with an ARN and
  resource ids are scrubbed and scanned while samples, including a 12-digit one, stay; the shape rule itself; and an
  end-to-end export → rescrub → scan. Re-scan of the 237 committed records with the new rule: 0 such labels, 0 leaks.
- LOW: audit §4 now shows 0,001949.

### Round 2 prompt for Codex

```
Re-review, read-only, PR #122 of Zero-D-Rift (branch hoang/drf-90-p7-scenarios). Do not run AWS, kind or terraform.
1. Round 1 MEDIUM: does is_samples() in experiments/lib/export_redact.py close the hole in walk(), leaks()
   and rescrub() without exempting anything that is not a Prometheus sample? Do the three new tests in
   tests/experiments/test_export_redact.py fail on the old code?
2. New in PR #122 (not yet reviewed): cost_calc.py window NOT_COMPUTED, opencost_idle.py, the
   includeIdle=true export change, timeline_normalize.py inputs (hash, collected_at), collect_timeline.sh,
   metrics_stack_check.py/.sh, and experiments/runs/P7-L3-20261202-01/window/ and derived/.
   False PASS, a number presented as the bill, or an identifier in committed output?
3. Audit P7_ACCEPTANCE_AUDIT_20261202.md after PR #122: is any scenario marked met beyond the evidence?
Verdict: APPROVE or REQUEST CHANGES, findings ranked HIGH / MEDIUM / LOW.
```

The prompt actually sent for round 2 was this one, adjusted in chat after PR #122 merged: it names `main` `0e13e90`
and adds the three Copilot fixes (item 3), so the idle number is recomputed by a second agent.

```
Re-review, read-only, Zero-D-Rift main at 0e13e90 (PR #122 merged). Do not run AWS, kind or terraform.
1. Round 1 MEDIUM: does is_samples() in experiments/lib/export_redact.py close the hole in walk(), leaks()
   and rescrub() without exempting anything that is not a Prometheus sample? Do the three new tests in
   tests/experiments/test_export_redact.py fail on the old code (130ec04)?
2. New in PR #122 (not yet reviewed): cost_calc.py window NOT_COMPUTED, opencost_idle.py, the
   includeIdle=true export change, timeline_normalize.py inputs (hash, collected_at), collect_timeline.sh,
   metrics_stack_check.py/.sh, and experiments/runs/P7-L3-20261202-01/window/ and derived/.
   False PASS, a number presented as the bill, or an identifier in committed output?
3. Copilot fixes in PR #122: opencost_idle.node_usd integrates each sample until the next one
   (n samples = n-1 steps; last sample held to window end only if end - last < step), so idle
   is 0.38464 USD, not 0.38742. Recompute it from the committed export. metrics_stack_check M4 now
   requires every Pod to be owned by an approved Deployment/StatefulSet/DaemonSet (no standalone
   Pod, no Job); M5 includes initContainers. Any bypass?
4. Audit docs/evidence/p7/P7_ACCEPTANCE_AUDIT_20261202.md at 0e13e90: is any scenario marked met
   beyond the evidence? Run: python -I -m unittest discover -s tests/experiments -v (expect 43 OK).
Verdict: APPROVE or REQUEST CHANGES, findings ranked HIGH / MEDIUM / LOW.
```

### Round 2 (2026-12-02, Codex on `main` `0e13e90`), verbatim as pasted by the owner

REQUEST CHANGES — reviewer: Codex.
SHA: `0e13e90d30b0d34eaa365df840867b04f3b36d9a`.
Finding MEDIUM vòng 1 đã đóng. Có 2 MEDIUM trong code mới, không làm sai các số P7 đã commit.

1. MEDIUM — [metrics_stack_check.py (line 53)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/metrics_stack_check.py:53): M4 suy ra ownership từ tên ReplicaSet.
Thêm ReplicaSet độc lập `prometheus-server-extra` và Pod của nó vào fixture stack hợp lệ: M1–M6 đều PASS, dù ReplicaSet không thuộc Deployment được duyệt.
Sửa tối thiểu: đọc thêm ReplicaSet trong [wrapper:24 (line 24)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/metrics_stack_check.sh:24), kiểm chuỗi controller thực bằng namespace/kind/name/UID: Pod → ReplicaSet → Deployment được duyệt; StatefulSet/DaemonSet cũng phải trỏ tới object thực.
Test nghiệm thu: chuỗi Deployment hợp lệ PASS; ReplicaSet độc lập có tên giống workload được duyệt phải FAIL M4.
2. MEDIUM — [opencost_idle.py (line 74)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/opencost_idle.py:74): thiếu `totalCost` bị thay bằng 0.
Với node series hợp lệ nhưng allocation `{"data":[{"tenant-a":{}}]}`, CLI trả rc=0, `allocated_usd=0`, `idle_share=1.00000`. Dữ liệu thiếu bị biến thành kết quả idle 100%.
Sửa tối thiểu: bắt buộc mỗi allocation row có `totalCost`; thiếu thì `Refused`, rc=4. Giữ `totalCost: 0` hợp lệ.
Test nghiệm thu: thiếu trường phải rc=4; số 0 khai báo rõ vẫn được chấp nhận; export thật vẫn cho 0,38464 USD.

Các phần còn lại:

* Redaction: Closed. `walk()`, `leaks()`, `rescrub()` xử lý đúng các nhãn `value`/`values` đã gây lỗi; mẫu số được giữ nguyên. Ba test mới trên code cũ: 2 FAIL, 1 ERROR do thiếu `is_samples()`.
* 43 test OK. Thêm 18 fixture redaction đều đúng; rescrub bản sao export không đổi các bản ghi JSONL.
* Chi phí khớp: node `0,6036049108` − allocation `0,21896` = idle `0,38464 USD`. Window `1,435160 USD`; hạng mục thiếu là `NOT_COMPUTED`, Bills vẫn `PENDING`.
* M5 kiểm initContainers đúng. Hash và thời điểm thu thập khớp fixture; `includeIdle=true` đã thêm nhưng chưa xác nhận runtime.
* Audit: không thấy claim đạt vượt evidence hiện có; không thấy số computed/OpenCost được gọi là hóa đơn. Quét dữ liệu đã commit không tìm thấy identifier riêng thuộc các loại yêu cầu.

Không sửa file; không chạy AWS, kind hay Terraform. Review runtime chỉ bằng fixture cục bộ.

### Claude's response to round 2

- MEDIUM 1: `metrics_stack_check.sh` now also reads `replicasets`. M4 follows the real controller chain: an
  index by (namespace, kind, UID), and a controller reference counts only when it points to an object in that
  index with the same name (`parent()`). Pod → ReplicaSet → approved Deployment (`deployment_of()`), or
  Pod → approved StatefulSet/DaemonSet. Every ReplicaSet must itself belong to an approved Deployment, so a
  look-alike ReplicaSet fails even before it has a Pod. Two new tests (both fail on `0e13e90`): the
  `prometheus-server-extra` case, with and without its Pod; and references to objects that do not exist (wrong
  Deployment UID, wrong ReplicaSet UID, a DaemonSet that is gone, a Pod in another namespace). The valid
  Deployment chain still passes.
- MEDIUM 2: `opencost_idle.py` reads every row through `total_cost()`: a missing, `null`, string, boolean or
  non-finite `totalCost` (the `__idle__` row included) is `Refused`, rc 4; an explicit `0` is accepted. Three new
  tests: the refusals (fail on `0e13e90`), the explicit 0, and the committed P7 export, which still gives node
  0,60360, allocated 0,21896, idle 0,38464 USD. `derived/opencost_idle.json` regenerated: byte-identical.
- 48 tests OK.

### Round 3 prompt for Codex

```
Re-review, read-only, Zero-D-Rift PR #123 (branch hoang/drf-90-p7-codex-r2). Do not run AWS, kind or terraform.
Only the two round 2 MEDIUM fixes:
1. experiments/lib/metrics_stack_check.py/.sh: can any Pod or ReplicaSet still pass M4 without a real
   controller chain (namespace, kind, name, UID) to an approved Deployment/StatefulSet/DaemonSet?
2. experiments/lib/opencost_idle.py: can a missing or invalid totalCost still become a number? Is an
   explicit 0 accepted, and does the committed P7 export still give idle 0,38464 USD?
Run: python -I -m unittest discover -s tests/experiments -v (expect 48 OK).
Verdict: APPROVE or REQUEST CHANGES, findings ranked HIGH / MEDIUM / LOW.
```

### Round 3 (2026-12-02, Codex on PR #123 `5c8c5f9`), verbatim as pasted by the owner

APPROVE — PR #123 tại `5c8c5f9f56bd96345477b16420a8dc239284d23e`.

* M4 — Closed. Kiểm controller thực theo namespace/kind/name/UID; từ chối ReplicaSet độc lập, reference sai hoặc thiếu controller chain. Wrapper đã đọc thêm ReplicaSet. [metrics_stack_check.py (line 37)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/metrics_stack_check.py:37), [metrics_stack_check.sh (line 24)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/metrics_stack_check.sh:24).
* Idle — Closed. Thiếu `totalCost`, sai kiểu hoặc NaN/Infinity đều bị từ chối với rc=4; số `0` khai báo rõ được chấp nhận. Export P7 vẫn cho idle 0,38464 USD. [opencost_idle.py (line 47)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/opencost_idle.py:47).

Findings: Không có finding mới trong hai bản sửa.
Kiểm tra: `python -I -m unittest discover -s tests/experiments -v` → 48 OK. Thêm 18 ca âm M4 và 13 ca dữ liệu chi phí lỗi đều bị chặn đúng.
Chỉ kiểm cục bộ; không sửa file, không chạy AWS, kind hay Terraform.

### Closing note (Claude)

Round 3 reviewed `5c8c5f9`. The only commits after it on this PR change evidence text (this record and the audit),
not code. Every finding of rounds 1–2 is closed. Not reviewed by Codex: anything run on a live cluster (M1–M6 and
`includeIdle=true` run at the next EKS window), and the Bills reconciliation of 03/12.

## Scenario 3 re-check (PR #124)

### Prompt for Codex

```
Review, read-only, Zero-D-Rift PR #124 (branch hoang/drf-90-p7-scenario3, head 9610c00). Do not run AWS, kind or terraform.
1. experiments/lib/cost_input_recheck.py: can a committed cost_input.json pass (MATCH) when an instance,
   a termination time, a volume, a role or a price differs from the re-read AWS data? Can a missing
   input become MATCH instead of exit 4?
2. Is anything in experiments/runs/P7-L3-20261202-01/recheck/cost_input_recheck.json an identifier
   (instance, launch template, account, ARN, IP)?
3. Audit and P7-T5.2 evidence: is scenario 3 marked met beyond what the recheck proves (limits stated)?
Run: python -I -m unittest discover -s tests/experiments -v (expect 51 OK).
Verdict: APPROVE or REQUEST CHANGES, findings ranked HIGH / MEDIUM / LOW.
```

### Round 1 (2026-12-02, Codex on PR #124 `9610c00`), verbatim as pasted by the owner

REQUEST CHANGES — reviewer: Codex.
SHA: `9610c0078a0493b580f1ccb95610327684982c0d`.
Ba finding MEDIUM trong checker:

1. [cost_input_recheck.py (line 172)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/cost_input_recheck.py:172) — Input thiếu hoặc instance bị đếm lặp vẫn MATCH.
Đã tái hiện rc=0 khi `instances` thiếu/rỗng, baseline thiếu giá On-Demand, termination hai phía đều `None`, hoặc cùng một instance xuất hiện dưới hai alias khác nhau. `collected_at.txt` rỗng cũng được chấp nhận.
Sửa tối thiểu: kiểm input bắt buộc trước khi so: instance không rỗng, đủ trường, timestamp hợp lệ, đủ giá cần dùng; thiếu dữ liệu → rc=4. Mỗi instance nguồn chỉ được ghép một lần.
Test: các ca trên phải bị từ chối; dữ liệu đầy đủ khớp vẫn rc=0, giá trị khác vẫn rc=1.
2. [cost_input_recheck.py (line 103)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/cost_input_recheck.py:103) — Tag volume có thể ghi đè role instance.
Helper gộp tag của mọi `resourceType`. Fixture instance mang tag `batch`, volume mang tag `baseline`, committed ghi `baseline` → vẫn MATCH.
Sửa tối thiểu: suy ra role từ tag của instance, không trộn tag volume.
Test: trường hợp trên phải MISMATCH; hai run thật vẫn MATCH.
3. [cost_input_recheck.py (line 60)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/cost_input_recheck.py:60) — Cộng mọi volume gp3 có thể che sai kích thước root.
Root 10 GB cộng data volume 10 GB vẫn MATCH với committed root 20 GB, trong khi cost contract chỉ tính root volume.
Sửa tối thiểu: chọn đúng root mapping; hoặc từ chối cấu hình nhiều mapping ngoài phạm vi P7. Không cộng gộp để đối chiếu root.
Test: root 10 + data 10 không được MATCH với root 20; root 20 hợp lệ vẫn MATCH.

Evidence hiện tại: Không tìm thấy identifier riêng trong JSON đã commit. Đã kiểm cục bộ 9/9 hash file thô khớp, hash hai `cost_input.json` khớp và chạy lại tái tạo đúng toàn bộ checks đã commit. Vì vậy, chưa thấy claim kịch bản 3 vượt bằng chứng của hai run thực tế; giới hạn “thu lại, không chứng minh byte gốc” đã nêu rõ.
Kiểm tra: 51 test OK; các finding trên được tái hiện bằng fixture bổ sung. Không sửa file, không chạy AWS, kind hay Terraform.

### Claude's response

- MEDIUM 1: `validate()` runs on every committed input before any comparison: instances present and non-empty,
  unique aliases that name a role, type, zone, Spot/On-Demand, RFC3339 launch and termination with termination
  after launch, `volume_gb`, the On-Demand price of every type, a Spot price for every Spot instance's type and
  zone, the gp3 price when a volume is counted. Anything missing is exit 4. `collected_at.txt` must hold an RFC3339
  time. An instance found again is matched once only, across all runs of the call (a second alias is a mismatch).
- MEDIUM 2: the role comes from the `tagSpecificationSet` entry with `resourceType` `instance` only.
- MEDIUM 3: the volume is the mapping on the instance's `rootDeviceName`, never a sum; any other EBS volume makes
  the instance a mismatch (it would be a cost the contract does not count).
- 5 new tests, all fail on `9610c00`; 56 tests OK. The two real runs still MATCH; the committed output only gains
  `already_matched: 0` per instance.

### Round 2 prompt for Codex

```
Re-review, read-only, Zero-D-Rift PR #124 (branch hoang/drf-90-p7-scenario3). Do not run AWS, kind or terraform.
Only the three round 1 MEDIUM fixes in experiments/lib/cost_input_recheck.py:
1. Can a missing, empty or invalid committed input still reach MATCH instead of exit 4? Can one instance
   found again still match two committed instances?
2. Can a tag on anything other than the instance set the role?
3. Can a non-root or extra EBS volume pass as the root volume size?
Run: python -I -m unittest discover -s tests/experiments -v (expect 56 OK).
Verdict: APPROVE or REQUEST CHANGES, findings ranked HIGH / MEDIUM / LOW.
```

### Round 2 (2026-12-02, Codex on PR #124 `df327a8`), verbatim as pasted by the owner

REQUEST CHANGES — SHA `df327a8824b1b88f01893a6d5c4efe929ac615d0`.
Trạng thái ba bản sửa: 1 — Sửa một phần; 2 — Đã đóng; 3 — Sửa một phần.

1. MEDIUM — [cost_input_recheck.py (line 240)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/cost_input_recheck.py:240): cùng instance ID vẫn có thể được ghép hai lần.
`used` theo chỉ số bản ghi, không theo instance ID. Fixture có hai bản ghi RunInstances cùng instance ID và hai alias committed → vẫn MATCH, rc=0. Retry idempotent có thể trả lại instance đã tạo. [AWS](https://docs.aws.amazon.com/ec2/latest/devguide/ec2-api-idempotency.html).
Sửa tối thiểu: giữ instance ID nội bộ, gộp bản ghi trùng và đánh dấu đã dùng theo ID; không đưa ID ra output. Test hai alias trỏ cùng instance phải không MATCH, kể cả qua hai run.
2. MEDIUM — [cost_input_recheck.py (line 122)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/cost_input_recheck.py:122): mapping trực tiếp che volume phụ trong launch template.
Khi RunInstances có mapping root 20 GB, helper bỏ qua toàn bộ mapping template. Fixture template có thêm data volume 10 GB vẫn MATCH. AWS giữ các mapping template không bị override theo device. [AWS](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/launch-instances-from-launch-template.html).
Sửa tối thiểu cho P7: từ chối tổ hợp template + mapping override chưa hỗ trợ; hoặc hợp nhất mapping theo device trước khi kiểm root/extra. Test trường hợp trên phải không MATCH.
3. LOW — [cost_input_recheck.py (line 248)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/cost_input_recheck.py:248): dòng giá bổ sung rỗng vẫn MATCH.
Thêm `on_demand["m6i.large"] = {}` vào input hợp lệ → `None == None`, rc=0. Không ảnh hưởng chi phí instance hiện tại nhưng validation vẫn lọt input thiếu.
Sửa tối thiểu: kiểm mọi dòng giá được khai báo có giá trị số hữu hạn; thiếu giá → rc=4. Thêm test dòng rỗng này.

Đã xác nhận: lọc tag `resourceType=instance` đóng finding role; các ca thiếu instance/giá bắt buộc/termination trước đây đã bị chặn. Bộ test 56 OK. Chạy lại với file thô P7 cục bộ vẫn tái tạo đúng MATCH đã commit.
Không sửa file; không chạy AWS, kind hay Terraform.

### Claude's response to round 2

- MEDIUM 1: records found again are keyed by instance id, kept internal (never in the output). Two events of the
  same id with the same record are one instance; two that disagree mark it as a conflict, and it matches nothing.
  `used` holds instance ids, across all runs of the call.
- MEDIUM 2: `launch_mappings()` starts from the launch template's mappings and overrides them device by device
  with the request's, as EC2 does; root and extra volumes are judged on the merged set. A request that names a
  template, or a version, not in the CloudTrail data (`$Latest`, `$Default`, a later version) gives no volume,
  so the instance does not match.
- LOW: every declared price row must hold a finite, non-negative number (On-Demand rows, every Spot row with type,
  zone and an RFC3339 time, gp3 when present), used or not; otherwise exit 4.
- 4 new tests, all fail on `df327a8`; 60 tests OK. The real re-check output is byte-identical (still MATCH).

### Round 3 prompt for Codex

```
Re-review, read-only, Zero-D-Rift PR #124 (branch hoang/drf-90-p7-scenario3). Do not run AWS, kind or terraform.
Only the round 2 fixes in experiments/lib/cost_input_recheck.py:
1. Can one instance id still match two committed instances (repeated events, one run or several)?
2. Can a launch template volume still be hidden by a request mapping, or an unknown template version pass?
3. Can a declared price row without a finite price still give exit 0?
Run: python -I -m unittest discover -s tests/experiments -v (expect 60 OK).
Verdict: APPROVE or REQUEST CHANGES, findings ranked HIGH / MEDIUM / LOW.
```

### Round 3 (2026-12-02, Codex on PR #124 `53da6bd`), verbatim as pasted by the owner

APPROVE — SHA `53da6bdc53ef65d3ce2d222f9c8f51c9e63224a6`.
Cả ba finding vòng 2 đã đóng:

1. Instance ID: gộp sự kiện lặp và đánh dấu đã dùng theo ID xuyên các run; bản ghi xung đột không được MATCH. [cost_input_recheck.py (line 150)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/cost_input_recheck.py:150), [dòng 277 (line 277)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/cost_input_recheck.py:277).
2. Volume/template: hợp nhất mapping theo device, giữ volume phụ để chặn; template hoặc version không biết không được MATCH. [dòng 104 (line 104)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/cost_input_recheck.py:104).
3. Giá: mọi dòng khai báo được kiểm; thiếu, sai kiểu hoặc không hữu hạn → rc=4. [dòng 198 (line 198)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/cost_input_recheck.py:198), [dòng 219 (line 219)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/cost_input_recheck.py:219).

Findings mới: Không có trong phạm vi yêu cầu.
Kiểm tra: 60 test OK; thêm 45 ca kiểm độc lập đều đúng kết quả mong đợi. Chạy lại từ file thô P7 cục bộ vẫn MATCH và tái tạo đúng checks đã commit.
Không sửa file; không chạy AWS, kind hay Terraform.

### Closing note (Claude)

Round 3 reviewed `53da6bd`. The commit after it on this PR changes evidence text only (this record and the
audit), not code. Every finding of rounds 1–2 on #124 is closed. Codex re-ran the checker on the local raw files
and got the committed MATCH. Not reviewed: the raw files themselves are on the owner's machine only (limit 1 of
`P7-T5.2_SCENARIO3_RECHECK_20261202.md`).
