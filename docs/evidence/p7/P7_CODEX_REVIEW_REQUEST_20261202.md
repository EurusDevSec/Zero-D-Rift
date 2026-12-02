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

_Chưa có. Owner dán kết luận của Codex vào đây, nguyên văn._
