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

## Round 2 (2026-12-02, Codex on `ccad072`), verbatim as pasted by the owner

The owner asked for this round after round 1 ("Cho Codex xem lại").

REQUEST CHANGES — PR #126 tại `ccad072af2fc7c57fc785f4f71e28970304ffbe4`. Còn hai điểm MEDIUM về mốc đo Argo CD và cách khớp chi phí baseline.

1. MEDIUM — (h) `reconciledAt` chưa chứng minh mốc Argo CD thấy commit lần đầu, và cận 5 giây đang áp sai. Với lần so sánh revision mới, Argo CD v3.5.7 ghi `reconciledAt` và `sync.revision` trong cùng bản cập nhật status. Nhưng timestamp được lấy trước khi so sánh, còn status được ghi sau. Ví dụ controller đã thấy commit ở giây 2, status được ghi ở giây 12, và lần đọc ở giây 10 vẫn thấy revision cũ. Giây 10 vì vậy chỉ là cận dưới của lúc revision xuất hiện trên API, không phải lúc controller thấy commit. Dùng giờ push làm `t0` cho ca không thấy commit cũng lệch §6. Sửa tối thiểu: khóa mốc quan sát qua API như một phép đo gần đúng, ghi hai lần đọc và chỉ áp cận 5 giây cho độ trễ polling API. Nếu hết hạn tính từ push mà các lần đọc vẫn thành công nhưng chưa thấy commit, giữ `FAILED_TIMEOUT` trong mẫu H3 bằng ngoại lệ rõ ở §4.1/§6/§11, để trống `t0` đo latency và lưu giờ push riêng. Thiếu history đơn thuần chỉ làm mất dữ liệu đối chiếu. [EXPERIMENT_PLAN:640 (line 640)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:640) · [Argo CD lấy timestamp trước khi so sánh](https://github.com/argoproj/argo-cd/blob/v3.5.7/controller/appcontroller.go#L1842-L1895) · [Argo CD ghi status](https://github.com/argoproj/argo-cd/blob/v3.5.7/controller/appcontroller.go#L1935-L1979)
2. MEDIUM — (c) Danh sách EC2 ghi `batch` cho cả hai arm, nhưng collector phân biệt `batch` và `baseline`. Đọc đúng câu hiện tại thì baseline có một instance theo `RunId`, còn danh sách EC2 có thể rỗng vì lọc sai role. Sửa tối thiểu: chỉ rõ `batch` cho optimized và `baseline` cho manual. So hai tập instance ID trước khi tạo alias. Phía optimized giữ tất cả ID đã ghi trong arm, kể cả node bị thay hoặc NodeClaim đã bị xóa. Nếu thiếu bằng chứng cho một node, giữ `UNATTRIBUTED`. Với cách đó, quy tắc so hai tập đủ để xử lý nhiều node. [EXPERIMENT_PLAN:525 (line 525)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:525) · [timeline_normalize.py (line 51)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/timeline_normalize.py:51) · [BASELINE_BATCH_MANUAL:246 (line 246)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/runbooks/BASELINE_BATCH_MANUAL.md:246)
3. LOW — (d)/(f)/(g) Đã khóa cách chọn cặp dự phòng theo freeze record. Không còn đường chọn theo tỉ lệ chi phí, và cặp dự phòng chỉ phục vụ H5. Còn một trường hợp câu chữ: freeze có thể đăng ký ít hơn ba cặp dự phòng, nhưng `INCONCLUSIVE` lại gắn với việc đã chạy cặp 8. Sửa thành hết các cặp trong freeze record mà chưa đủ năm cặp Spot hợp lệ. [EXPERIMENT_PLAN:569 (line 569)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:569) · [EXPERIMENT_PLAN:588 (line 588)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:588)
4. LOW — §15.9 thiếu trường cho alias đã yêu cầu ở (c). `capacity_type`, `h5_pair_class`, `h5_pair_kind` và `cost_attribution` khớp. Bổ sung danh sách alias theo arm hoặc tham chiếu rõ đến danh sách trong evidence. Đồng bộ các trường timestamp với cách sửa (h), gồm giờ push riêng và các mốc đọc status. [EXPERIMENT_PLAN:538 (line 538)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:538) · [EXPERIMENT_PLAN:682 (line 682)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:682)

Đã đóng: (e) lấy mốc muộn nhất của Pod, Node và EC2. ADR-0010 phương án B yêu cầu xóa VPC lab và xác nhận cả VPC lẫn default SG đã biến mất. ADR-0011 tách đúng việc dọn tài nguyên của trial khỏi việc Terraform xóa DB nguồn cuối window. [EXPERIMENT_PLAN:592 (line 592)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:592) · [ADR-0010:77 (line 77)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/adr/ADR-0010_P8_SECURITY_GROUP_DRIFT_MECHANISM.md:77) · [ADR-0011:80 (line 80)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/adr/ADR-0011_P8_RECOVERY_DATABASE_AND_WORKFLOW.md:80)

### Claude's response to round 2

Claude checked both MEDIUM points before editing. In `controller/appcontroller.go` at v3.5.7,
`now := metav1.Now()` is taken at line 1958, `CompareAppState` runs at line 2013 and
`persistAppStatus` at line 2318. In `timeline_normalize.py`, `role_of` returns `baseline` for the tag
`zero-drift.io/role=baseline` and `batch` for `karpenter.sh/nodepool`. Both findings hold. Round 1's
(h) fix was wrong: Claude read `reconciledAt` as the comparison time without checking where `now` is
set.

| Finding | Change |
|---|---|
| MEDIUM (h) | §15.7: `t0` = time of the first API read showing the commit (`argocd_api_read`), the stand-in SPEC-P8 P8-T4.1 already names. The previous read is recorded too. The 5 s bound covers only the API polling delay; the controller-to-status delay is stated as unobservable. Not observed within the timeout from the push: included `FAILED_TIMEOUT`, `t0_source=none`, push time stored separately. Pointer notes added in §4.1 and §11.1 (§6 already points to §15). Missing history alone only loses the cross-check. `reconciledAt` is a cross-check. |
| MEDIUM (c) | §15.2: EC2 role `batch` for optimized, `baseline` for manual; instance-ID sets compared before aliasing; the optimized list keeps every ID recorded in the arm, including replaced nodes and deleted NodeClaims; a node missing from one list gives `UNATTRIBUTED`. |
| LOW (d) | §15.3: stop point and `INCONCLUSIVE` refer to the last reserve pair in the freeze record, not to "pair 8". |
| LOW §15.9 | Added `arm_instance_aliases`, `request_pushed_at_utc`, `argocd_first_seen_read_utc`, `argocd_previous_read_utc`, `argocd_reconciled_at_utc`; `t0_source` is `argocd_api_read` or `none`; `t0_lower_bound_utc` removed. |

Evidence P8-T1 pins, S9c, now records lines 1958, 2013 and 2318. Codex has not reviewed these fixes.

## Round 3 (2026-12-02, Codex on `68830c0`), verbatim as pasted by the owner

The owner asked for this round after round 2 ("Codex vòng 3").

**APPROVE** — PR #126 tại `68830c0a15eacc5e30db9fa830d624fbb893698b`. Cả bốn finding vòng 2 đã đóng. Có một ghi chú LOW không chặn duyệt.

| Bản sửa | Kết quả |
|---|---|
| **(h) Mốc `t0`** | Lần đọc đầu thấy đúng commit là mốc đo gần đúng. Cận 5 giây chỉ áp cho polling API. Nếu đọc API thành công nhưng hết hạn vẫn chưa thấy commit, `FAILED_TIMEOUT` ở lại mẫu H3, `t0` để trống và giờ push lưu riêng. Quy tắc này nhất quán với §4.1, §6, §10 và §11. [EXPERIMENT_PLAN:662](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:662) |
| **(c) Gán chi phí** | `batch` cho optimized và `baseline` cho manual khớp `role_of()`. Hai tập instance ID được so trước khi đặt alias, giữ cả node bị thay. Thiếu ID ở một tập thì `UNATTRIBUTED`. [EXPERIMENT_PLAN:537](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:537) · [timeline_normalize.py:51](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/timeline_normalize.py:51) |
| **(d) Điểm dừng H5** | Dừng khi đủ năm cặp Spot hợp lệ. Nếu chạy hết các cặp đã đăng ký trong freeze record mà vẫn thiếu, kết quả là `INCONCLUSIVE`, kể cả khi đăng ký ít hơn ba cặp dự phòng. [EXPERIMENT_PLAN:588](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:588) · [EXPERIMENT_PLAN:602](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:602) |
| **§15.9 Manifest** | Có `arm_instance_aliases`, giờ push, hai mốc đọc API và các timestamp đối chiếu. `t0_source` khớp hai trường hợp `argocd_api_read` và `none`. [EXPERIMENT_PLAN:705](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:705) |

**LOW — Tên chỉ số đối chiếu.** `deployStartedAt − t0` có thể âm nếu sync bắt đầu trước lần runner đọc thấy revision. Đổi tên “sync wait” thành “chênh lệch giữa lúc bắt đầu sync và lần đọc đầu” và giữ nguyên dấu. Việc này không ảnh hưởng đến tiêu chí PASS. [EXPERIMENT_PLAN:681](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:681)

### Claude's response to round 3

The LOW note is fixed in §15.7. "Sync wait" is now "the difference between the sync start and the
first read" (`deployStartedAt − t0`), its sign is kept, and the text says it can be negative and is
not used in any PASS rule. No other change. Codex approved `68830c0`; this one-sentence wording fix
came after that approval, and Codex has not seen it.
