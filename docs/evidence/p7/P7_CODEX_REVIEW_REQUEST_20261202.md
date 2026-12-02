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
