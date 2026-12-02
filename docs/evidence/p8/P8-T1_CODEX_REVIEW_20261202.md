# P8-T1: Codex review of PR #126 (EXPERIMENT_PLAN 0.3.0 (c)–(i), ADR-0010, ADR-0011), 02/12/2026

Candidate: PR #126, branch `hoang/drf-92-p8-t1-pins-adr`, reviewed at `94c3e4a`. Between `94c3e4a`
and `fbe2b50` there are only renames (window names, the version label 0.3.0) and one Linear mapping
row; the contract text Codex read did not change. Reviewer: Codex, read-only (no AWS, kind or
Terraform). The owner asked for this review on 02/12 as a one-off. Reason: the amendment changes how
H1–H3 and H5 are measured before any official data. The verdict is copied as the owner pasted it.

Note on names: Codex writes "W1". The project names this window **window 03/12**
(`P8-L3-20261203-01`), the first P8 window.

## Round 1 (2026-12-02, Codex on `94c3e4a`), verbatim as pasted by the owner

REQUEST CHANGES — PR #126 tại `94c3e4a8c4456c0a561403de89a68782471773bf`. Ba điểm MEDIUM cần chốt trước khi duyệt amendment vì có thể làm sai kết luận H1–H3 hoặc H5.
Findings

* MEDIUM — (h) `deployStartedAt` làm mốc `t0` muộn hơn hợp đồng. Argo CD v3.5.7 dùng trường này cho lúc bắt đầu sync, sau khi controller đã thấy revision. Khoảng chờ sync bị bỏ khỏi phép đo, nên có thể kéo p95 xuống dưới ngưỡng. Lỗi sync cũng có thể không tạo history, dù controller đã thấy commit. Sửa: lấy lần đầu ghi nhận đúng revision làm `t0`. Nếu dùng poll status 5 giây, ghi rõ đây là mốc quan sát gần đúng và khóa cách đo trước W1. Giữ `deployStartedAt` để đối chiếu, ghi refresh là bước cố định của runner, và giữ lỗi controller sau `t0` trong mẫu H3. [EXPERIMENT_PLAN:589 (line 589)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:589) · [Argo CD v3.5.7](https://github.com/argoproj/argo-cd/blob/v3.5.7/controller/sync.go#L375-L381)
* MEDIUM — (d)/(f)/(g) Tỉ lệ mọi cặp giúp thấy thiên lệch, nhưng chưa khóa cách bổ sung cặp H5. §15.5 cho phép thêm cặp sau fallback và chỉ ghép trước lúc chạy cặp mới. §12.2 yêu cầu khóa số lượng, thứ tự và mapping trước trial chính thức đầu tiên. Sửa: ghi sẵn trong freeze record các cặp dự phòng, thứ tự arm, điều kiện kích hoạt và điểm dừng. Chốt luôn cặp dự phòng có thuộc 20 trial H2/H3 hay chỉ phục vụ H5. Báo kết luận primary với phạm vi cặp hoàn tất chạy Spot, kèm tỉ lệ trên tất cả cặp có đủ chi phí và số attempt thất bại hoặc thiếu dữ liệu. Nếu hết kế hoạch mà chưa đủ năm cặp Spot hợp lệ, ghi `INCONCLUSIVE`. [EXPERIMENT_PLAN:539 (line 539)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:539) · [EXPERIMENT_PLAN:570 (line 570)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:570) · [EXPERIMENT_PLAN:418 (line 418)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:418)
* MEDIUM — (c) `RunId` chưa đủ để gán đúng chi phí cho từng arm. EC2NodeClass hiện không gắn `RunId` theo trial. Collector P7 chọn instance theo vai trò và khoảng thời gian, nên chạy calculator thành công chưa chứng minh đã tính đủ node của arm. Sửa: ghi rõ cách đối chiếu danh sách instance với từng arm trong hợp đồng. Có thể dùng collector hiện tại với khoảng thời gian của arm và kiểm lại theo NodeClaim cùng timeline EC2. Nếu thiếu hoặc không xác định được instance thuộc arm nào, cặp đó chưa đủ dữ liệu để tính H5. [EXPERIMENT_PLAN:523 (line 523)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:523) · [EC2NodeClass:39 (line 39)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/gitops/platform/batch/ec2nodeclass.yaml:39) · [timeline_normalize.py (line 140)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/timeline_normalize.py:140)
* LOW — (e) Một câu gọi lần poll thấy EC2 `terminated` là end time. Nếu Node vẫn còn, end time phải chờ Node biến mất. Đổi câu đó thành “mốc EC2” và giữ mốc muộn nhất của Pod, Node và EC2. Như vậy (e) chỉ diễn đạt lại §6. [EXPERIMENT_PLAN:553 (line 553)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:553)
* LOW — ADR-0010, phương án B. Default SG của VPC lab riêng, không có attachment hay đường ra Internet, không tự vi phạm negative boundary 2/3. Theo ADR, owner vẫn phải duyệt B trước W1. Nếu chọn B, sửa câu teardown để xác nhận VPC lab đã bị xóa và default SG đã biến mất, vì xóa object qua Git không đủ. [ADR-0010:66 (line 66)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/adr/ADR-0010_P8_SECURITY_GROUP_DRIFT_MECHANISM.md:66) · [ADR-0010:75 (line 75)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/adr/ADR-0010_P8_SECURITY_GROUP_DRIFT_MECHANISM.md:75) · [AWS VPC default security groups](https://docs.aws.amazon.com/vpc/latest/userguide/default-security-group.html)
* LOW — ADR-0011, inventory giữa hai trial. D5–D10 khớp SPEC, nhưng câu “không còn instance tiền tố recovery” cũng bao gồm DB nguồn mà D5 giữ lại để reset. Sửa thành không còn DB restored và snapshot của trial, rồi Terraform xóa DB nguồn khi teardown window. [ADR-0011:33 (line 33)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/adr/ADR-0011_P8_RECOVERY_DATABASE_AND_WORKFLOW.md:33) · [ADR-0011:80 (line 80)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/adr/ADR-0011_P8_RECOVERY_DATABASE_AND_WORKFLOW.md:80)

Mapping ban đầu và thứ tự tuần tự ở (f)/(g) phù hợp với hợp đồng. `10/10` mô tả 20 slot ban đầu. Nếu báo cân bằng tenant trên mẫu cuối, giữ tenant của slot bị loại khi chạy trial thay thế. (i) đã khóa warm-up bằng `run_id` riêng và `official=false` trong kế hoạch, nên không có đường đổi trial chính thức thành warm-up. [EXPERIMENT_PLAN:574 (line 574)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:574) · [EXPERIMENT_PLAN:604 (line 604)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:604)
A11 xác nhận contract đã là 0.2.0 từ 25/11. Dòng D13 trong SPEC chỉ đổi nhãn amendment thành 0.3.0. ADR-0010 giữ (a)–(b) ở `PENDING_SPIKE` đúng chủ ý. [EXPERIMENT_PLAN:5 (line 5)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:5) · [SPEC-P8 A11:139 (line 139)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:139) · [SPEC-P8 D13:527 (line 527)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:527)

### Claude's response to round 1

Before changing anything, Claude checked the Argo CD claim in the source at tag `v3.5.7`, on 02/12.
`controller/sync.go` writes history only under `state.Phase.Successful()`, and passes the operation's
`StartedAt` as `deployStartedAt`. `controller/appcontroller.go` sets `status.reconciledAt` in the same
update as `status.sync.revision` when it compares with the latest revision. The finding holds
(evidence P8-T1 pins, S9c). Claude also checked that the baseline instance carries its manual
`RunId` and that the `EC2NodeClass` tags are static. Both points of finding (c) hold.

| Finding | Change |
|---|---|
| MEDIUM (h) `t0` | §15.7 rewritten. `t0` = `reconciledAt` at the first 5 s read showing the commit, with a lower bound from the previous read; the 5 s bound is declared and the method is locked before window 03/12. If Argo CD never shows the commit, the trial is `FAILED_TIMEOUT` (included) with `t0` = push. Errors after `t0` stay in H3. `deployStartedAt` is a cross-check; the report shows the sync wait. Refresh is a fixed runner step. |
| MEDIUM (d)/(f)/(g) reserve pairs | §15.3: at most three reserve pairs (6–8), with their run IDs, arm order, trigger (`ON_DEMAND_FALLBACK` or `INCOMPLETE`, never a ratio) and stop point, all in the freeze record. They serve H5 only, not the 20 H2/H3 trials. The primary ratio is over `SPOT` pairs. The report adds the all-complete-pairs ratio and the fallback, `INCOMPLETE` and total counts. Fewer than five `SPOT` pairs after pair 8 gives `INCONCLUSIVE`. §15.5 and §15.6 point to it. |
| MEDIUM (c) attribution | §15.2: per-arm rule. A claim list (NodeClaims recorded during the arm, or the baseline's `RunId` tag) must equal the EC2 list (collector, batch role, arm window). Otherwise the arm is `UNATTRIBUTED`, the pair is `INCOMPLETE` and gets no ratio. |
| LOW (e) | §15.4: the first `terminated` poll is the "EC2 observation"; the end waits for the last of Pod, Node and EC2. |
| LOW ADR-0010 B | Consequences: if B is chosen, teardown deletes the lab VPC and inventory confirms both the VPC and its default SG are gone. |
| LOW ADR-0011 | Consequences: between trials, no restored instance and no trial snapshot; the source instance stays (D5); end of window, nothing with the recovery prefix. |
| Note: tenant of replacements | §15.6: a replacement takes the tenant of the slot it replaces, so the included sample keeps 10/10. |

New manifest fields in §15.9: `h5_pair_kind`, `cost_attribution`, `t0_lower_bound_utc`,
`argocd_deploy_started_at_utc`; `t0_source` values changed. The amendment stays `PROPOSED` until the
owner approves (c)–(i). Codex has not reviewed these fixes. Per the owner's rule, they go to the
end-of-phase batch review unless the owner asks for round 2.
