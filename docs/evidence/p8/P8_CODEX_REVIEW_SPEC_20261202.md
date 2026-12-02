# P8 — Codex review of the SPEC-P8 candidate (02/12/2026)

Candidate: `.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md`, PR #125, branch
`hoang/drf-23-p8-spec`. Base: `main` `a0885d7`. Reviewer: Codex, read-only (no AWS, kind
or Terraform). Every verdict is copied as the owner pasted it.

## Round 1 (2026-12-02, Codex on PR #125 `a539343`), verbatim as pasted by the owner

**REQUEST CHANGES** — PR #125, commit `a5393439397e85328e4fa74f45862ac5c36e4d9f`, đối chiếu với `main` tại `a0885d7`. Hai điểm cần sửa trước tiên là cách ứng dụng chuyển sang DB đã restore và cách bảo vệ shared RAG DB khi chạy SQL phá dữ liệu.

| Mức | Finding | Sửa tối thiểu trong SPEC |
|---|---|---|
| **HIGH** | **D8 không chuyển được ứng dụng sang DB restored.** P4 đọc lại username/password từ secret, nhưng mỗi lần kết nối vẫn dùng host lấy từ `DB_HOST` lúc khởi động. Hơn nữa, `DROP TABLE` không nhất thiết ngắt kết nối đang mở. App có thể vẫn truy cập DB cũ trong khi verifier kiểm checksum trên DB mới. [SPEC-P8:451](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:451) · [serve.py:245](R:/_Projects/Eurus_Workspace/Zero-D-Rift/workloads/rag-sandbox/src/ragsandbox/serve.py:245) · [db.py:68](R:/_Projects/Eurus_Workspace/Zero-D-Rift/workloads/rag-sandbox/src/ragsandbox/db.py:68) | Giao cho `recovery-app` trách nhiệm đọc host từ secret và bỏ kết nối cũ khi host đổi. Trong lab hai DB đã lên kế hoạch, giữ DB cũ còn nhận kết nối và chỉ PASS khi **chính app** đọc được dấu xác nhận riêng của DB restored, không redeploy. |
| **HIGH** | **Guard kiểm tên/tag RDS nhưng sự cố D6 là lệnh SQL.** IAM có thể từ chối RDS API trên shared DB mà vẫn không chặn được `DROP TABLE` trên một kết nối PostgreSQL dùng nhầm endpoint và credential có quyền. Ca âm hiện tại chỉ nêu tên shared instance. [SPEC-P8:323](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:323) · [SPEC-P8:449](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:449) · [ADR-0008:64](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/adr/ADR-0008_P4_SHARED_RDS_OWNERSHIP_SECRETS_AND_WORKLOAD_IAM.md:64) | Lấy endpoint từ đúng instance đã kiểm tên/tag, chỉ dùng credential SQL riêng của recovery và đối chiếu đích trước DDL. Ca âm ở L2 phải chứng minh tên/tag đúng nhưng endpoint hoặc secret trỏ DB khác thì dừng **trước** `DROP`. |
| **MEDIUM** | **D13(e) làm yếu tiêu chí scale-down.** Pod `Pending` hoặc `Succeeded` vẫn còn nhưng thỏa “không Running”. Kubernetes Node cũng có thể đã biến mất trong khi EC2 vẫn tính tiền. Contract yêu cầu bằng chứng ở cả Kubernetes và AWS. [SPEC-P8:456](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:456) · [EXPERIMENT_PLAN:214](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:214) | Giữ end event đã đăng ký: workload Pod đã biến mất, Node đã biến mất và EC2 batch instance đã terminate. Lấy mốc muộn nhất. |
| **MEDIUM** | **H4 có hai mốc khóa contract khác nhau.** D1/D2 và §10 nói khóa trước pilot, nhưng task duyệt v0.2.0 nằm *sau* pilot. Spike còn thu cả thời gian M1–M3 trước khi chọn mutation. SPEC có nói rõ M2/M3 yếu hơn M1, nhưng bảng traceability vẫn dễ khiến kết quả M2/M3 được đọc thành đạt §9.3 gốc. [SPEC-P8:270](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:270) · [SPEC-P8:385](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:385) · [SPEC-P8:468](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:468) | Ghi trước spike quy tắc chọn theo khả năng reconcile, không chọn theo latency. Ngay sau spike, trước dry trials T2 và pilot, chốt mutation, end event và `--poll` bằng revision được owner duyệt. Nếu đổi sang M2/M3, ghi thay đổi theo ver3 §15.2 và giữ kết quả M1 riêng. |
| **MEDIUM** | **Checklist restore thiếu DB parameter group mà §12 nói sẽ truyền rõ.** Người triển khai theo T3.1 có thể để RDS tự chọn group mặc định. D5/D6 cũng chưa thống nhất ai xóa DB nguồn do Terraform sở hữu để lần dry recovery thứ hai bắt đầu đúng trạng thái. [SPEC-P8:325](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:325) · [SPEC-P8:448](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:448) · [AWS RDS restore](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_RestoreFromSnapshot.html) | Ghi parameter group đã chọn vào lệnh restore và kiểm lại cấu hình D9 trước khi switch. Giao Terraform reset/xóa source, workflow dọn snapshot và restored instance, rồi mới bắt đầu trial kế tiếp. |
| **MEDIUM** | **D14 nói thu hẹp role trước pilot, checklist lại làm sau pilot.** Làm đúng thứ tự §5 vẫn có thể chạy W3 bằng role `AdministratorAccess` dù owner chọn phương án thu hẹp trước. [SPEC-P8:379](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:379) · [SPEC-P8:457](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:457) | Nếu owner chọn D14 đề xuất, chuyển bước thu hẹp role và chạy lại access negatives lên trước T4.2. Nếu chọn hoãn, ghi rõ W3 dùng role rộng trong yêu cầu duyệt window. |

Các đối chiếu còn lại:

- **Phạm vi và H6.** Không thấy cắt số mẫu chính thức, teardown, inventory trễ hay teach-back. Hai dry recovery của P8 không thay cho ngưỡng chính thức **4/5**. Mốc RTO/RPO đúng về định nghĩa: từ SQL xác nhận sự cố đến khi app khỏe, đã reconnect và checksum đạt; RPO tính từ timestamp của dòng cuối thực sự restore đến sự cố. Finding D8 quyết định liệu có đo được đúng end event đó. [SPEC-P8:339](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:339) · [SPEC-P8:432](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:432) · [EXPERIMENT_PLAN:231](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:231)
- **§2 và provider — LOW.** A7 còn ghi minor chưa pin trong khi pin là **17.11**. A8 có collector và `export_manifest.json`, nhưng trên base chưa thấy writer cho **run manifest** đầy đủ theo contract §8. Sửa hai dòng và ghi phần writer còn lại vào T4.1 đã có. Riêng lập luận H4 là hợp lý: source đúng tag chuyển `ingress`/`egress` sang status và khai báo rule thành resource riêng. Việc M1 không được sửa vẫn chỉ là dự đoán. Có thể đóng luôn A4 ở mức source: binary EC2 dùng `--poll`, mặc định `10m`, jitter 5%. [SPEC-P8:127](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:127) · [VERSION_MATRIX:174](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/VERSION_MATRIX.md:174) · [export_redact.py:236](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/lib/export_redact.py:236) · [provider config v2.8.1](https://github.com/crossplane-contrib/provider-upjet-aws/blob/v2.8.1/config/namespaced/ec2/config.go#L190-L201) · [EC2 provider flags](https://github.com/crossplane-contrib/provider-upjet-aws/blob/v2.8.1/cmd/provider/ec2/zz_main.go#L87)
- **P8-T0 — LOW.** W1 có thể đóng đúng phần còn thiếu mà không cần chạy lại batch chỉ để lặp bằng chứng. Ghi rõ điều kiện là `RESULT: PASS` M1–M6 **và cả hai probe `docs-qa` đều PASS**, trên đúng EKS window trước thay đổi P8. Hiện checklist chỉ đòi “result recorded” cho probe. Khi cập nhật audit, dẫn lại platform smoke và batch đã PASS ở P7; `includeIdle=true` thuộc scenario 2. [SPEC-P8:234](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:234) · [P7 audit:57](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/evidence/p7/P7_ACCEPTANCE_AUDIT_20261202.md:57)
- **Chi phí và lịch — LOW.** `1.435160 / 4.231666667 = 0.33915 USD/h`, nên **0.34 USD/h** đúng là trung bình computed của window P7, đã gồm batch. Chỉ số giờ lấy từ log là cận trên; gọi **tổng tiền** là cận trên chưa có căn cứ vì `logging` và `other` chưa tính, Bills còn `PENDING`. Rủi ro 09/12 đã nêu rõ: nếu freeze cuối 05/12 thì chỉ còn ba ngày trọn vẹn trước ngày nộp, trong khi ver3 từng dự toán riêng P9 là 44–48 giờ. [SPEC-P8:534](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:534) · [window_cost.json:93](R:/_Projects/Eurus_Workspace/Zero-D-Rift/experiments/runs/P7-L3-20261202-01/window/window_cost.json:93) · [ver3:380](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/de_cuong_tot_nghiep_ver3.md:380)
- **Bảo mật.** Không thấy identifier thật hoặc bước yêu cầu mở ingress ra Internet trong candidate. Một chỗ cần áp dụng redaction sớm là evidence của spike: CloudTrail có thể chứa caller ARN và SG ID ngay ở T1, trước khi harness T4 tồn tại. Giữ raw ngoài Git và chỉ đưa alias, timestamp, action, outcome vào evidence T1. [SPEC-P8:94](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:94) · [SPEC-P8:270](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:270)

Review chỉ đọc source, tài liệu và dữ liệu đã commit. Không sửa file, không chạy AWS, kind hay Terraform.

### Claude's response to round 1

Claude checked each cited line on `a539343` before changing anything. `serve.py` passes the fixed
`self.endpoint` to every connect. `db.py` takes `host` from that endpoint. EXPERIMENT_PLAN §6 already
registers "Pod absent **and** EC2 instance/Node terminated, later event" for scale-down.
VERSION_MATRIX pins PostgreSQL `17.11`. Claude also read the provider flag source at tag `v2.8.1`
(`cmd/provider/ec2/zz_main.go`) on 02/12: `--poll` has a default of `10m` and jitter is hard-coded to
5 % of it. `--sync` has a default of `1h` and `--max-reconcile-rate` a default of `100`.

| Finding | Change in SPEC-P8 |
|---|---|
| HIGH D8 | D8 now holds the switch. `recovery-app` takes host and port from the secret on every re-read. A changed host drops the open connection. The secret is re-read on a fixed interval (`SECRET_RELOAD_SECONDS`), and the report records that interval as a factor of RTO. After restore the workflow writes a per-trial nonce into a `recovery_marker` table on the restored instance. The old instance stays up and accepts connections. The end event needs the app's own health response to report that nonce. New P8-T3.1 items cover the app change with its unit test and the kind proof with two databases. A5 and the reconnect risk are rewritten. |
| HIGH SQL guard | `recover.sh` takes the endpoint only from the describe result of the instance whose name and tag it has just checked. It never takes the endpoint from input or from a secret. It connects only with a recovery-only SQL login, which does not exist on the shared database. On the same connection, just before the DDL, it checks an identity row in the database against the checked instance name. A new L2 negative points the name and tag at a good recovery target but the endpoint or the secret at another database, and must stop before `DROP`. Negative boundary 4 and scenario 6 are extended. |
| MEDIUM D13(e) | Item (e) now restates the registered event. The Pod object is gone in every phase, the Node object is gone, and the EC2 instance is `terminated`. The latest of the three is the end. It is a clarification only, with no weaker rule. |
| MEDIUM H4 lock | A selection rule is committed before the spike: choose by reconcile ownership (corrected or not, clean or not), never by latency. EXPERIMENT_PLAN v0.2.0 moves to P8-T1 D. Items (c)–(i) are approved before W1. Items (a)–(b), meaning mutation, end event and `--poll`, are approved by the owner after the spike and before the first P8-T2 C dry trial. Registering M2/M3 is a ver3 §15.2 change, and M1 is reported separately. The traceability row says that M2/M3 does not meet the original §9.3 text. |
| MEDIUM restore parameters | The restore line names the DB parameter group, the same one the source instance uses. A D9 configuration check runs before the switch. D5/D6: the workflow never deletes the Terraform-owned source. Reset means the writer recreates the schema on the same source, or Terraform `-replace` if the source is in doubt. The workflow removes the trial snapshot and the restored instance, and switches the secret back. The next trial starts only when inventory shows no leftover. |
| MEDIUM D14 | If the owner takes the proposal, narrowing the role and rerunning the access negatives is the first step of P8-T4.2, before the pilot set. If the owner defers it, the W3 window request states that the role is broad. |
| LOW §2 | A7 now says `17.11` is pinned. A8 says no full run-manifest writer exists yet, and P8-T4.1 adds it. A4 and S4 are `SOURCE_VERIFIED`. |
| LOW P8-T0 | Pass needs `RESULT: PASS` for M1–M6 and both `docs-qa` probes PASS, in the same EKS window before any P8 change. The audit update cites the P7 platform smoke and batch PASS. `includeIdle=true` is labelled scenario 2. |
| LOW cost and schedule | Only the hours are an upper bound. `logging` and `other` are `NOT_COMPUTED` and Bills are `PENDING`, so the total is not called a bound. The schedule risk adds: a freeze at the end of 05/12 leaves three full days before 09/12, while ver3 estimated P9 alone at 44–48 h. |
| Security | P8-T1 C: raw CloudTrail and describe output stay outside Git. The T1 evidence holds only alias, UTC time, action and outcome. |
| D1–D16 wording | §1 and P8-T1 A now say D1–D17. |

### Round 2 prompt for Codex

```
Re-review, read-only, Zero-D-Rift PR #125 (branch hoang/drf-23-p8-spec), file
.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md, against your round 1
(docs/evidence/p8/P8_CODEX_REVIEW_SPEC_20261202.md). Do not run AWS, kind or terraform.
1. D8: can recovery-app still serve from the old instance while the verifier passes on the
   restored one? Is the nonce end event and the reload interval enough to measure RTO honestly?
2. D6 target binding: can the SQL incident still reach the shared database (endpoint, secret,
   login, identity row, same connection)? Is the L2 negative sufficient?
3. D13(e), the H4 lock point (P8-T1 D, before the first P8-T2 C dry trial), the traceability row
   for ver3 §9.3: any remaining way to read M2/M3 as the original text or to choose by latency?
4. Restore parameter group, D9 check, source reset (D5/D6), D14 order before the pilot.
5. Any new contradiction between §0–§13 introduced by this revision; anything in ver3 reduced.
Verdict: APPROVE or REQUEST CHANGES, findings ranked HIGH / MEDIUM / LOW.
```

## Round 2 (2026-12-02, Codex on PR #125 `e61e070`), verbatim as pasted by the owner

REQUEST CHANGES — PR #125 tại `e61e07002556e681415e9c851280558d49f076c5`. Còn một điểm chặn duyệt về mốc kết thúc RTO. Hai lỗi HIGH vòng 1 đã được xử lý ở mức SPEC.
Findings

* MEDIUM — D8 chốt RTO trước khi checksum PASS. D8 gọi lúc app trả nonce là end event, trong khi T3.1 chạy verifier sau đó. Nếu app trả nonce ở giây 20 và checksum PASS ở giây 35, contract yêu cầu RTO là 35 giây. Sửa tối thiểu: gọi nonce là mốc xác nhận reconnect. Chốt RTO ở mốc muộn nhất khi app khỏe, app đọc đúng nonce và checksum PASS. Checksum FAIL thì trial FAIL dù app đã trả nonce. [SPEC-P8:513 (line 513)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:513) · [SPEC-P8:364 (line 364)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:364) · [EXPERIMENT_PLAN:216 (line 216)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/docs/experiments/EXPERIMENT_PLAN.md:216)
* LOW — §4 và D5 mô tả khác nhau về DB nguồn sau mỗi trial. §4 yêu cầu xóa hoặc đưa DB nguồn vào retain allowlist, còn D5 giữ DB nguồn do Terraform quản lý để reset giữa hai trial. Đồng bộ §4 với D5: reset source giữa các trial, dọn snapshot và DB restored sau mỗi trial, xóa source khi teardown window. [SPEC-P8:222 (line 222)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:222) · [SPEC-P8:510 (line 510)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:510)

Các điểm đã đóng

* D8 — Chuyển DB. App đọc lại secret định kỳ, bỏ kết nối khi host đổi và phải tự đọc nonce từ kết nối đang dùng khi DB cũ vẫn còn chạy. Verifier PASS riêng lẻ không đủ để trial PASS. Ghi `SECRET_RELOAD_SECONDS` cùng RTO là phù hợp. [SPEC-P8:375 (line 375)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:375)
* D6 — Bảo vệ shared DB. Endpoint đến từ instance vừa kiểm tra, login chỉ có trên recovery DB và identity được kiểm trên chính kết nối sẽ chạy DDL. Ca âm L2 đủ ở mức SPEC: sai endpoint hoặc secret phải dừng trước `DROP` và DB bên kia giữ nguyên. [SPEC-P8:366 (line 366)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:366)
* D13(e) và H4. Scale-down giữ đủ ba điều kiện Pod, Node và EC2. Mutation và `--poll` được duyệt trước dry trial đầu tiên, quy tắc chọn loại latency khỏi quyết định, và M2/M3 được ghi rõ là thay đổi theo §15.2 với M1 báo riêng. [SPEC-P8:282 (line 282)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:282) · [SPEC-P8:304 (line 304)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:304) · [SPEC-P8:518 (line 518)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:518) · [SPEC-P8:530 (line 530)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:530)
* Restore và D14. Parameter group được truyền rõ, D9 yêu cầu kiểm cấu hình trước switch, và nếu owner chọn thu hẹp quyền thì access negatives chạy trước pilot. Số mẫu chính thức, ngưỡng H6 4/5, teardown và cổng học vẫn được giữ. [SPEC-P8:356 (line 356)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:356) · [SPEC-P8:428 (line 428)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:428) · [SPEC-P8:487 (line 487)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:487)

Review chỉ đọc tài liệu và diff. Không chạy AWS, kind hay Terraform.

### Claude's response to round 2

| Finding | Change in SPEC-P8 |
|---|---|
| MEDIUM RTO end | The nonce is now the **reconnect confirmation**. RTO ends at the latest of three events: app healthy, nonce reported, checksum PASS. A checksum FAIL fails the trial even after the nonce. This is applied in D8, the `recover.sh` line of P8-T3.1 and scenario "A controlled incident is recovered". It matches EXPERIMENT_PLAN §6 H6 ("App health, reconnect and sentinel checksum all pass"). |
| LOW §4 vs D5 | The scenario "Recovery leaves nothing behind" is split. After each trial, the snapshot, the restored instance and temporary secrets are removed, the secret is switched back and the source schema is reset. At window teardown, Terraform destroys the source with its module. Anything kept is on the retain allowlist with an expiry. |

### Round 3 prompt for Codex

```
Re-review, read-only, Zero-D-Rift PR #125 (branch hoang/drf-23-p8-spec), only the round 2 fixes in
.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md (record:
docs/evidence/p8/P8_CODEX_REVIEW_SPEC_20261202.md). Do not run AWS, kind or terraform.
1. Can RTO still end before checksum PASS, or can a trial pass with a checksum FAIL (D8, P8-T3.1, §4)?
2. Is the source instance lifecycle now the same in §4, D5, D6 and P8-T3.1 (reset per trial,
   destroyed by Terraform at teardown)?
3. Any new contradiction introduced by this revision.
Verdict: APPROVE or REQUEST CHANGES, findings ranked HIGH / MEDIUM / LOW.
```

## Round 3 (2026-12-02, Codex on PR #125 `c44726c`), verbatim as pasted by the owner

APPROVE — PR #125 tại `c44726c3c659e68cec47b2e9b4a7233d9135095a`. Hai finding vòng 2 đã đóng. Không có finding mới trong phần thay đổi.

* MEDIUM — RTO, đã đóng. §4, P8-T3.1 và D8 đều lấy mốc muộn nhất khi app khỏe, app trả đúng nonce và checksum PASS. Nếu app đã trả nonce mà checksum FAIL, trial vẫn FAIL. [§4:214 (line 214)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:214) · [P8-T3.1:369 (line 369)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:369) · [D8:520 (line 520)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:520)
* LOW — Vòng đời DB nguồn, đã đóng. §4, D5, D6 và P8-T3.1 nhất quán: workflow dọn tài nguyên của trial, trỏ secret về DB nguồn và reset schema giữa các trial. Terraform xóa DB nguồn khi teardown window. [§4:224 (line 224)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:224) · [P8-T3.1:388 (line 388)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:388) · [D5/D6:517 (line 517)](R:/_Projects/Eurus_Workspace/Zero-D-Rift/.agent/specs/SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md:517)

Đã đối chiếu tài liệu và diff `e61e070..c44726c`. `git diff --check` sạch trong phạm vi SPEC.

### Closing note (Claude)

Round 3 reviewed `c44726c`. The commit after it on this PR changes only this record and the status lines of
SPEC-P8 (§0, §9.3), not the contract. Every finding of rounds 1–2 is closed. Not reviewed by Codex: the
runtime behaviour, which the spike (P8-T1 C) and the labs observe. The owner approved D1–D17 as proposed on 02/12 ("Duyệt tất cả").
