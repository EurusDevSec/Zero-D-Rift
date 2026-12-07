# Zero D-Rift Experiment Plan

```yaml
document_status: APPROVED_CONTRACT
contract_version: 0.3.0
phase: P1
created_at: 2026-09-29
approved_at: 2026-09-29
approved_by: owner
official_collection_started: false
amended_at: 2026-11-25
amendment: "0.2.0: batch path on CPU nodes per ADR-0009 (accepted 17/11); thresholds, samples and formulas unchanged"
amendment_0_3_0: "2026-12-02 (SPEC-P8 D13, §15): items (c)-(i) APPROVED by the owner 2026-12-02 about 15:15Z (§15.10); items (a)-(b) APPROVED by the owner 2026-12-07 about 05:00Z after the drift spike (H4 = M3, poll 60 s), before the first P8-T2 C dry trial. Thresholds and samples unchanged"
```

## 1. Purpose and evidence boundary

Tài liệu này chốt phương pháp đo trước khi Zero D-Rift thu trial chính thức. Nó
không chứa kết quả runtime và không chứng minh bất kỳ giả thuyết nào đã đạt.

Các nhãn bắt buộc:

| Nhãn | Ý nghĩa |
| --- | --- |
| `TARGET` | Ngưỡng trong đề cương cần kiểm chứng, không phải kết quả. |
| `SYNTHETIC` | Dữ liệu giả chỉ dùng kiểm tra schema/pipeline; luôn bị loại khỏi phân tích chính thức. |
| `OBSERVED` | Dữ liệu lấy từ một run thật với evidence liên kết. |
| `INCLUDED` | Trial hợp lệ theo contract và được đưa vào primary analysis. |
| `EXCLUDED` | Trial được giữ lại nhưng không đưa vào primary analysis vì một reason code định trước. |
| `FAILED` | Trial hợp lệ đã bắt đầu nhưng không đạt acceptance checks; không đồng nghĩa với `EXCLUDED`. |

Batch trials (H2, H3 batch, H5, node scale-down) chạy trên node CPU do Karpenter tạo vì
quota G/VT bị AWS từ chối (ADR-0009). Mọi dataset, bảng và slide của các trial này mang nhãn
`CPU_SUBSTITUTE_FOR_GPU`. Không ngoại suy kết quả CPU sang GPU.

Negative boundaries:

- Không dùng các số “3–5 ngày”, “12–15 bước” hoặc tỷ lệ lỗi doanh nghiệp nếu
  không có nguồn độc lập; manual baseline là quy trình tham chiếu do owner thực hiện.
- Không thu trial chính thức trước khi mỗi golden path chạy end-to-end trên EKS
  ít nhất một lần và campaign contract được freeze.
- Không sửa timeout, success rule, exclusion rule hoặc workload profile sau khi
  xem kết quả để làm giả thuyết dễ đạt hơn.
- Không xóa failed/excluded trial, hard-code metric vào report hoặc trộn
  `SYNTHETIC` với `OBSERVED`.
- Không lưu account ID, ARN đầy đủ, credential, token, secret, database password
  hoặc tenant data trong manifest/raw dataset.

## 2. Scope and prerequisites

Contract chỉ bao phủ phạm vi ver3:

- một AWS account sandbox, `us-east-1`, một EKS cluster;
- hai tenant mô phỏng và hai golden path `RAGSandbox`, `BatchTrainingJob`;
- configuration remediation của một Security Group PoC;
- recovery trên RDS PoC/clone tách khỏi shared RDS;
- cost comparison cho cùng một batch workload profile;
- security/isolation negative tests hỗ trợ claim, không biến soft tenancy thành
  production-grade hard isolation.

Mỗi campaign chỉ được freeze khi có đủ:

1. clean or explicitly recorded Git state và immutable commit SHA;
2. pinned component/chart/image/provider versions hoặc digest;
3. Region/AZ, instance type, capacity type và workload profile;
4. UTC clock check cho workstation, cluster và evidence collector;
5. pre-run inventory, Budget status, remaining gross envelope và teardown owner;
6. positive end-to-end smoke test cho path tương ứng;
7. approved timeout, success checks, exclusion codes và expected evidence paths;
8. no unresolved secret-redaction finding.

Thiếu precondition làm campaign chưa sẵn sàng; không được bắt đầu `t0` rồi loại
trial sau đó chỉ vì setup chưa hoàn thành.

## 3. Registered hypotheses and supporting measurements

Các ngưỡng là `TARGET` từ đề cương:

| ID | Primary question and decision rule | Minimum official sample |
| --- | --- | ---: |
| H1 | `RAGSandbox` với shared pre-provisioned RDS có successful-trial `p95 <= 300 s` từ Argo CD nhận revision hợp lệ đến app readiness và DB query pass. | 20 RAG trials |
| H2 | `BatchTrainingJob` có successful-trial `p95 <= 900 s` từ Argo CD nhận request hợp lệ đến training process bắt đầu. | 20 batch trials |
| H3 | Mỗi blueprint đạt provisioning success `>= 18/20`; luôn báo `success/total`, không chỉ phần trăm. | 20/blueprint |
| H4 | Security Group được đưa về desired state với remediation `p95 <= 120 s`; cả 20 trial phải có end event hợp lệ để claim PASS. | 20 drift trials |
| H5 | Tổng variable compute cost của KEDA + Karpenter + Spot thấp hơn ít nhất 40% so với On-Demand always-on trong matched workload profile. | >= 5 matched pairs |
| H6 | Recovery thành công ít nhất `4/5`; báo RTO/RPO quan sát được, không đặt mục tiêu hai phút. | 5 recovery trials |

Supporting measurements không phải giả thuyết độc lập:

| Measurement | Minimum |
| --- | ---: |
| Manual interactions và commands | 5 manual baseline runs/blueprint + IDP logs tương ứng |
| Drift detection time | Cùng 20 H4 trials |
| Node scale-down time (node CPU do Karpenter tạo, ADR-0009) | Cùng 20 batch trials |
| Isolation/policy pass rate | Mỗi major policy/config commit |
| Teardown inventory | Mọi paid AWS window/campaign |

Một trial có thể phục vụ nhiều metric chỉ khi mapping được khai báo trước trong
manifest. Ví dụ, năm optimized cost arms có thể là subset định trước của 20 H2
trials nếu cùng workload profile và có đầy đủ cost evidence.

## 4. Trial unit and campaign structure

### 4.1. Trial unit

> Amendment 0.3.0 §15.7 adds one exception for H1/H2/H3. A request commit that Argo CD never reports
> within the timeout, counted from the push, is an included `FAILED_TIMEOUT` with no latency `t0`.

Một trial là một attempt độc lập có `run_id` duy nhất, bắt đầu tại event `t0` đã
định nghĩa và kết thúc bằng success, failure, timeout hoặc safety abort. Cleanup
và inventory của trial trước phải hoàn tất trước `t0` của trial sau, trừ shared
platform resources đã được allowlist.

Smoke/warm-up run luôn có `official=false` và không được retroactively đổi thành
official sau khi thấy kết quả. Official latency trials chạy tuần tự để tránh một
trial tranh capacity với trial khác, trừ khi campaign version khác đăng ký rõ một
concurrency experiment. H1 luôn dùng shared RDS đã pre-provision theo canonical
scope; không được diễn giải duration này là thời gian tạo RDS instance mới.

Run ID format:

```text
zdr-<experiment-id>-<UTC YYYYMMDDThhmmssZ>-<sequence>
```

Ví dụ: `zdr-h1-20261020T010203Z-007`. `run_id` không chứa account, tenant thật,
email hoặc secret.

### 4.2. State classification

- `cold_request`: không còn per-request Kubernetes/AWS resource từ trial trước;
  shared EKS controllers và shared RDS có thể tồn tại theo allowlist.
- `batch_optimized`: queue/event mới, không có batch node do Karpenter tạo từ trial trước.
- `batch_baseline`: cùng input/profile với optimized arm; một node CPU On-Demand
  cùng instance type được provision thủ công và giữ qua idle window đã khóa.
- `drift_clean`: Security Group khớp desired state trước mutation.
- `recovery_clean`: recovery DB/clone, snapshot và sentinel checksum đã xác minh;
  shared demo RDS không phải target.

State sai sau preflight nhưng trước `t0` không tạo official trial. State bị sai
sau `t0` do platform/controller là observed failure.

## 5. Reproducible manual baseline

Manual baseline là runbook CLI/Kubernetes/AWS có version control do owner thực
hiện; không đại diện quy trình doanh nghiệp. Dùng AWS Console chỉ khi API/CLI
không cung cấp evidence cần thiết và phải ghi rõ interaction.

### 5.1. Interaction counting rule

Một manual interaction là một hành động human-triggered: chạy một command,
submit form, approve/merge, trả lời prompt, manual retry hoặc sửa cấu hình. Passive
wait không phải interaction. Một script chạy một lần là một interaction nhưng
phải ghi `automated_actions_count`; không được giấu nhiều thao tác tự động bằng
cách gọi chúng là “một bước”. Commands, interactions, wait time, error và remedial
action được ghi riêng.

### 5.2. RAGSandbox manual baseline

Mỗi baseline run dùng cùng acceptance checks với IDP path:

1. xác nhận preflight, identity, Region và clean per-request inventory;
2. tạo namespace, ServiceAccount/RBAC, quota và required policies;
3. tạo/cấu hình S3 scope và least-privilege access cho sandbox;
4. tạo logical database/schema, DB role và secret reference trên shared RDS;
5. deploy application/service và cấu hình identity/secret reference;
6. chờ readiness rồi chạy independent DB-connectivity/query check;
7. ghi interactions, commands, waits, errors, evidence và inventory;
8. teardown per-request resources theo allowlist.

Baseline start là lúc owner bắt đầu bước 1. End là thời điểm cả readiness và DB
query pass; nếu không pass trong `manual_rag_timeout_seconds`, run là failed.

### 5.3. Batch manual baseline

Mỗi baseline arm dùng input, image, dataset/checkpoint target và acceptance checks
giống optimized arm:

1. xác nhận preflight, queue/event state, S3 target và no pre-existing batch node;
2. provision một approved On-Demand CPU node cùng instance type với optimized arm bằng runbook thủ công;
3. xác minh node join, label/taint và workload identity;
4. submit training Job và ghi marker khi process thực sự bắt đầu;
5. xác minh job complete và checkpoint/artifact tồn tại trong S3;
6. giữ On-Demand node trong locked idle window;
7. thu hồi node/capacity rồi xác minh EC2/EBS/public-IP inventory;
8. ghi interactions, commands, waits, errors và evidence.

Không dùng Spot price giả định cho manual arm. Variable compute cost lấy từ
observed On-Demand usage; EKS/RDS/network fixed cost báo riêng.

### 5.4. Baseline safety limits and IDP comparator

- `manual_rag_timeout_seconds = 5400`.
- Manual batch readiness stop = 3600 giây; workload execution stop = 2700 giây;
  locked idle window = 1800 giây; teardown stop = 1800 giây.
- Vượt stop rule sau baseline start là failed baseline run, không tự động exclude.
- IDP interaction log dùng cùng counting rule: tạo/submit PR, review/merge, manual
  approval, retry hoặc repair đều được đếm; controller actions là automated actions.
- Không so “một YAML” với hàng chục AWS API calls bằng cách đếm không đồng nhất;
  báo cả human interactions, command invocations và automated actions.
- Manual-vs-IDP duration/interaction difference là descriptive comparison; Task 6
  không đặt trước một phần trăm cải thiện không có trong giả thuyết ver3 và không
  suy rộng thành số liệu doanh nghiệp.

## 6. Event, timeout and acceptance contract

> Amendment 0.3.0 (§15) fixes the H1/H2 `t0` source (h), restates the node scale-down end (e)
> and, after the spike, the H4 mutation and end event (a). Where §15 is more precise, §15 governs.

Tất cả raw timestamps dùng RFC 3339 UTC. Polling interval mặc định là 5 giây và
tạo measurement uncertainty tối đa một poll interval; API/event timestamp được
ưu tiên khi có.

| Experiment | `t0` | End event | Timeout / stop rule | Success rule |
| --- | --- | --- | ---: | --- |
| H1 RAG provisioning | Argo CD first observes target Git revision containing valid request | Later of app readiness pass and independent DB query pass | 900 s | Both checks pass; required child resources ready; no unresolved degraded condition |
| H2 batch readiness | Argo CD first observes target revision/request | Training container emits versioned `TRAINING_STARTED` marker after process begins | 1,800 s | Correct Job/Pod, batch node created by Karpenter (CPU, ADR-0009) and identity; marker arrives before timeout |
| H3 provisioning success | Same `t0` as H1/H2 | All blueprint acceptance checks pass | RAG 900 s; batch full-path 4,500 s | Pass within timeout; otherwise valid failure |
| H4 drift detection | AWS mutation API returns success for injected PoC SG rule | First controller condition/event/log detects divergence | 600 s | Detection evidence references intended managed resource |
| H4 drift remediation | Same successful mutation acknowledgement | AWS describe confirms injected rule absent and valid desired rules retained | 600 s | Remediated without deleting valid rule or entering reconcile loop |
| Node scale-down | Job completes or queue reaches locked zero event | Workload Pod absent and EC2 batch instance/Node terminated; use later event | 1,800 s | Both Kubernetes and AWS absence checks pass |
| H5 cost arm | Locked workload request/event begins | Workload completes plus 1,800 s idle window and cost window closes | Workload 2,700 s; teardown 1,800 s | Same profile completes; evidence covers runtime, capacity type, idle and teardown |
| H6 recovery | Controlled incident on recovery DB/clone is acknowledged | App health, reconnect and sentinel checksum all pass | 5,400 s safety stop | Correct recovery target restored; checksum matches; shared RDS unchanged |
| Policy/isolation suite | Versioned suite starts | All expected allow/deny assertions finish | 900 s | Allowed path succeeds and every registered forbidden path is denied |

Timeout là planned stop rule, không phải result target. H1/H2/H4 vẫn so observed
duration với target ở mục 3. Khi timeout xảy ra sau `t0`, trial là `FAILED_TIMEOUT`
và không được loại khỏi success-rate denominator.

### 6.1. Exact event notes

- Argo CD `Synced=True` chỉ đánh dấu start/reconciliation evidence; không phải
  provisioning success.
- H1 end dùng check độc lập ngoài Pod phase: app health/readiness và DB query.
- H2 end không dùng `Pod=Running`; process phải emit marker sau khi code bắt đầu.
- H4 mutation chỉ thêm rule PoC allowlisted và phải log mutation request/response
  timestamp; không drift resource shared/production.
- H6 RTO = recovery `t0` đến end event. RPO = incident timestamp trừ timestamp
  của record cuối cùng có trong restored snapshot.

## 7. Matched-pair cost contract

> Amendment 0.3.0 (§15) adds the per-run cost definition (c), the Spot rule for counting a pair (d)
> and the pair-to-trial mapping (f, g).

Mỗi H5 pair khóa cùng:

- application/image digest, dataset/input size, CPU/memory request và success marker;
- Region; AZ được ghi observed và khác biệt phải được báo cáo;
- instance type allowlist, storage, checkpoint behavior và workload timeout;
- 1,800-second idle window;
- logging/metric configuration;
- trial ordering được xen kẽ `baseline -> optimized` và `optimized -> baseline`
  khi khả thi để giảm time-of-day/capacity bias.

Primary saving ratio:

```text
(sum(baseline_variable_compute_usd) - sum(optimized_variable_compute_usd))
/ sum(baseline_variable_compute_usd)
```

Decision H5 PASS khi ratio `>= 0.40`, có ít nhất 5 valid pairs và không pair nào
được ghép sau khi đã xem cost. Báo thêm pairwise ratio, median, range, capacity
errors và On-Demand fallback. `billing_pending` không được biến thành zero.

Variable compute chỉ gồm batch EC2 runtime và attached compute storage đã định nghĩa.
EKS control plane, system nodes, RDS, snapshots, public IPv4, logging và data
transfer được báo riêng; OpenCost là allocation evidence, AWS Billing/Cost data
là reconciliation source khi đã cập nhật.

## 8. Run manifest and evidence schema

Mỗi run có một immutable manifest JSON. Required logical fields:

| Group | Required fields |
| --- | --- |
| Identity | `schema_version`, `contract_version`, `run_id`, `campaign_id`, `experiment_id`, `hypothesis_ids`, `trial_number` |
| Classification | `data_class`, `official`, `inclusion_status`, `exclusion_reason_code`, `result_status` |
| Source | `commit_sha`, `git_dirty`, component/chart/image/provider versions/digests |
| Environment | account alias only, Region, AZ, cluster alias, tenant alias, Kubernetes/EKS version |
| Workload | blueprint, profile ID, input size/hash, instance type, capacity type, storage, idle window, timeout |
| Time | preflight, `t0`, detected, ready/started/completed, scale-down, recovery, teardown and billing-observed timestamps in UTC |
| Result | duration fields, acceptance-check map, error class/code, retry/remediation count |
| Human work | `manual_interactions`, `commands_count`, `automated_actions_count`, wait seconds |
| Cost | gross variable compute, fixed categories, source, billing status and observed-at timestamp |
| Evidence | relative paths and SHA-256 for events/logs/inventory/checksum/cost data; redaction result |
| Cleanup | retain allowlist, delete inventory, post-teardown inventory and orphan count |

Allowed `result_status` values:

```text
PASS
FAILED_TIMEOUT
FAILED_ACCEPTANCE
FAILED_CAPACITY
FAILED_IDENTITY
FAILED_POLICY
FAILED_CONTROLLER
SAFETY_ABORT
DRY_RUN_SCHEMA_ONLY
```

Unknown cause is recorded as `FAILED_UNKNOWN`, not guessed. Error message is
redacted and limited; full secret-bearing stdout/stderr is never committed.

### 8.1. Evidence layout

```text
experiments/runs/<campaign_id>/<run_id>/
  manifest.json
  events.jsonl
  inventory-before.json
  inventory-after.json
  acceptance.json
  logs-redacted/
  cost/
  hashes.sha256
```

Paths are planned conventions; directories are created by later implementation
tasks, not by P1. Raw evidence stays immutable. Redacted/presentation derivatives
live separately and retain a hash/reference to raw input.

## 9. CSV and JSONL analysis contract

Canonical trial data is JSONL, one object per line. CSV is a flattened derivative
for statistics and charts.

### 9.1. Trial CSV header

```csv
schema_version,contract_version,run_id,campaign_id,experiment_id,hypothesis_ids,trial_number,data_class,official,inclusion_status,exclusion_reason_code,result_status,blueprint,profile_id,commit_sha,region,az,instance_type,capacity_type,t0_utc,end_utc,duration_seconds,timeout_seconds,manual_interactions,commands_count,automated_actions_count,variable_compute_usd_gross,fixed_cost_usd_gross,billing_status,error_class,evidence_manifest_sha256
```

### 9.2. Event JSONL shape

```json
{"schema_version":"1.0","run_id":"<id>","event_at_utc":"<RFC3339 UTC>","event_type":"<registered event>","source":"argocd|kubernetes|aws|workload|operator","status":"<value>","evidence_ref":"<relative path>","synthetic":false}
```

### 9.3. Analysis outputs

Reproducible analysis script later generates, without hard-coded results:

- `trial_ledger.csv`: every observed/synthetic/excluded/failed run;
- `summary_by_experiment.csv`: attempted, included, excluded, success/total,
  min, max, p50, p95 and sample standard deviation when meaningful;
- `hypothesis_decisions.json`: target, observed, PASS/FAIL/INCONCLUSIVE and reason;
- latency/scale-down/drift charts with included/excluded counts;
- matched cost-pair table and saving-ratio calculation;
- recovery table containing all five RTO/RPO/checksum outcomes;
- `dataset_freeze.json` with input hashes and analysis version.

## 10. Statistical and decision rules

1. Success rate denominator includes all `INCLUDED` official trials, including
   valid failures and timeouts. Report `x/20` for H3.
2. Latency p50/p95 uses successful included trials and states `n_success`; failed
   or censored trials are reported beside the distribution, never silently dropped.
3. p50 is the ordinary median. p95 uses nearest-rank `x[ceil(0.95*n)]` on sorted
   successful durations. With small `n`, publish all points and label uncertainty.
4. H1/H2 require their latency target; H3 independently evaluates reliability.
   Passing one does not imply passing the other.
5. H4 can be called PASS only when all 20 included trials have a valid remediation
   end event and nearest-rank p95 is at most 120 seconds.
6. H5 uses aggregate sums across pre-matched pairs; fixed platform costs do not
   enter the primary numerator but remain visible in total PoC cost.
7. H6 PASS requires at least 4/5 checksum/reconnect successes. Report every RTO
   and RPO value; p95 with five samples is descriptive, not a strong population claim.
8. Sample standard deviation is reported only for at least two numeric observations.
9. Missing or delayed billing data produces `PENDING`/`INCONCLUSIVE`, never zero.

## 11. Inclusion, failure and exclusion rules

### 11.1. Included failures

> Amendment 0.3.0 §15.7: a request commit that Argo CD never reports within the timeout, counted
> from the push, is also an included failure (`FAILED_TIMEOUT`, no latency `t0`).

Sau `t0`, các trường hợp sau vẫn là official valid failure và ở trong denominator:

- timeout;
- EC2/Spot insufficient capacity hoặc EC2 quota failure;
- IAM/IRSA, policy, network, controller, webhook hoặc application error;
- reconcile loop, wrong Ready condition, failed checkpoint hoặc failed teardown;
- operator chạy đúng runbook nhưng system trả lỗi.

### 11.2. Pre-registered exclusion reason codes

Trial vẫn được giữ nhưng có thể `EXCLUDED` khỏi primary analysis chỉ với một code:

| Code | Điều kiện |
| --- | --- |
| `SYNTHETIC_NOT_OFFICIAL` | Dry/schema data có `data_class=SYNTHETIC`. |
| `WARMUP_NOT_OFFICIAL` | Smoke/warm-up run được khai báo trước và có `official=false`. |
| `DUPLICATE_RUN_ID` | Collector tạo duplicate identity trước analysis. |
| `WRONG_ARTIFACT_VERSION` | Evidence chứng minh run dùng artifact khác frozen campaign. |
| `CLOCK_SKEW_OUT_OF_BOUND` | Predefined clock check vượt 2 giây và làm duration không tin cậy. |
| `EVIDENCE_PIPELINE_FAILURE` | Required start/end evidence mất do collector, không phải system under test. |
| `OPERATOR_PROTOCOL_VIOLATION` | Operator không làm theo frozen runbook; deviation có audit record. |
| `SAFETY_ABORT_BEFORE_T0` | Stop vì budget/security trước registered start; không phải trial đã bắt đầu. |

AWS capacity, application failure hoặc adverse result sau `t0` không phải exclusion.
Một excluded official attempt được thay bằng trial mới để đạt required included
sample, nhưng ledger phải công bố attempted/included/excluded và reason.

Exclusion do owner/reviewer phê duyệt trước primary analysis. Nếu phát hiện reason
mới sau collection, không sửa v1 âm thầm: tạo contract/dataset version mới, ghi
amendment và chạy lại toàn bộ analysis, đồng thời giữ v1.

## 12. Retention, freeze and change control

### 12.1. Trial retention

- Failed/excluded trial, event, inventory và error class được giữ như successful run.
- Raw evidence read-only/immutable sau capture; mọi redaction tạo derivative mới.
- `hashes.sha256` bao phủ manifest và raw files; secret scan chạy trước publish.
- AWS billing data có thể đến muộn; append evidence bằng versioned file và timestamp,
  không sửa observed event timestamps.
- Retain/delete AWS resource tuân `docs/finops/COST_PLAN.md`, không giữ resource
  tính phí chỉ để giữ evidence khi file export đã đủ.

### 12.2. Campaign freeze

Trước official trial đầu tiên, tạo freeze record gồm:

- contract version và commit SHA;
- experiment/profile/config/timeout/exclusion definitions;
- planned run IDs/count/order và matched-pair mapping;
- component/image/provider digests;
- expected evidence paths và analysis-script version;
- owner approval timestamp.

Sau trial đầu tiên, thay đổi material tạo campaign version mới. Không trộn trial
giữa versions trong primary analysis; comparative/sensitivity analysis phải ghi rõ.

### 12.3. Dataset freeze

Sau khi đủ sample và delayed billing evidence:

1. khóa ledger, inclusion/exclusion decision và hashes;
2. tạo `dataset_freeze.json` với file list, SHA-256, timestamp và commit;
3. chạy secret scan và reproducible analysis từ raw input;
4. lưu output, tool/runtime version và exit status;
5. chỉ sau đó mới viết hypothesis result vào report.

## 13. Synthetic dry manifest

File `docs/experiments/examples/SYNTHETIC_RUN_MANIFEST.json` kiểm tra field names
và JSON parsing. Nó bắt buộc có:

```text
data_class=SYNTHETIC
official=false
inclusion_status=EXCLUDED
exclusion_reason_code=SYNTHETIC_NOT_OFFICIAL
result_status=DRY_RUN_SCHEMA_ONLY
```

Mọi analysis script phải reject synthetic row khỏi official numerator,
denominator và percentile computation.

## 14. Task 6 review gates

### Functional gate

- [x] Registered H1–H6 target/sample boundaries match ver3.
- [x] Manual RAG/batch baselines and interaction counting are reproducible.
- [x] Start/end events, timeouts and success/failure rules are explicit.
- [x] Failed trials are retained; exclusions use pre-registered reason codes.
- [x] Run manifest, CSV/JSONL and analysis output contracts are defined.
- [x] Dataset freeze/change-control rules precede official collection.
- [x] One manifest is clearly `SYNTHETIC` and excluded from official metrics.

### Owner/learning gate

- [x] Owner explains why timeout/system failure after `t0` is not an exclusion.
- [x] Owner explains why baseline and exclusion rules must be frozen before results.
- [x] Owner approves contract v0.1.0 or requests a change before freeze.

Owner teach-back on 2026-09-29 correctly distinguished a real system outcome
after `t0` from an invalid measurement and explained why changing timeout,
success or exclusion rules after seeing results would bias the dataset.

Task 6 functional and learning gates are complete. Contract v0.1.0 is approved.
Approval is not a campaign freeze: no official trial may start until a campaign
freeze record exists and the later implementation preconditions are satisfied.

## 15. Amendment 0.3.0 (SPEC-P8 D13)

```yaml
amendment: 0.3.0
source: SPEC-P8 D13 (approved as a rule by the owner 2026-12-02); P8-T1 D
status: APPROVED   # (c)-(i) APPROVED 2026-12-02; (a)-(b) APPROVED 2026-12-07 (H4 = M3, poll 60 s)
official_collection_started: false
unchanged: thresholds, minimum samples, timeouts, success rules, exclusion codes, formulas of §7 and §10
```

Why now: each item below is a gap or an ambiguity in 0.2.0 that would otherwise be decided after
seeing data, which §12.2 and ver3 §15.2 forbid. No official trial has run, so this is a change made
before data collection, recorded here with its reason. The label is 0.3.0 because 0.2.0 is already
the ADR-0009 CPU amendment of 25/11.

Timing: items (c)–(i) are approved by the owner **before window 03/12**. Items (a)–(b) are written
from the drift spike (P8-T1 C) and approved by the owner **right after it, before the first P8-T2 C
dry trial**; without that approval no H4 dry trial runs.

### 15.1. Items (a)–(b): H4 mutation, end event, poll interval (APPROVED 2026-12-07)

- **(a)** The registered H4 mutation and its end event. Selection rule, fixed before the spike
  (SPEC-P8 P8-T1 C): the mutation is chosen by reconcile ownership only (is it corrected, is the
  correction clean, does it loop), never by how fast it was corrected. If the registered mutation is
  not the §6 "injected rule" (M1), the change is also recorded under ver3 §15.2 and the M1 result is
  kept and reported on its own as a limitation.

  **Spike result** (window `P8-L3-20261207-01`, provider `--poll=1m`, one run each, `official=false`):

  | Mutation | Outcome | Duration | Detection | Repeat corrections |
  |---|---|---|---|---|
  | M1 add an unknown rule (tcp 8443) | `NOT_CORRECTED` within 600 s + 300 s | — | — | 0 |
  | M2 revoke the declared rule | `CORRECTED` (recreated: new rule ID) | 18.2 s | `event:CreatedExternalResource` 10.2 s | 0 |
  | M3 change the declared rule's source to `192.168.252.0/24` | `CORRECTED` (updated in place: same rule ID) | 27.1 s | `event:UpdatedExternalResource` 18.9 s | 0 |

  **Registered H4 mutation: M3.** M2 and M3 both pass the ownership rule (corrected, clean, no loop);
  speed was not used. M3 is registered because it models the security-relevant drift (an existing
  rule silently widened to another source) and its correction is a reconcile of the same rule back
  to its declared value, not a replacement. M1 is not corrected: the pinned provider owns only the
  declared rules (`SecurityGroupIngressRule`), not the full rule list of the group. This is reported
  as a limitation with the spike evidence; §6 "injected rule" is replaced by M3 under ver3 §15.2.

  **Definitions for H4 (M3):** `t0` = `response_utc` of the injector's
  `ModifySecurityGroupRules` call. End event = the first poll (every 5 s) after `t0` in which the
  declared rule is present with its declared source again, after at least one poll in which it was
  not. `duration_s` = end − `t0`. The run is `CORRECTED` only if the state then stays desired for the
  300 s watch period; a later departure counts in `repeat_corrections` (`CORRECTED_THEN_DIVERGED`).
- **(b)** The provider `--poll` value, recorded in every H4 run manifest
  (`provider_poll_interval_s`) and printed next to every H4 number in the report. **Value: 60 s**
  (`--poll=1m`, set in the provider's runtime config; jitter fixed in the binary). Detection time is
  bounded below by the poll, so H4 measures the reconcile mechanism at this setting, not the fastest
  possible correction.

### 15.2. Item (c): per-run cost

Variable compute of one run is computed by `experiments/lib/cost_calc.py` under
`docs/finops/COST_MEASUREMENT.md` (SPEC-P7 D4, D5):

```text
per instance  = Σ over price segments (billed seconds in segment / 3600 × USD per hour)
              + root volume GB × billed seconds × (USD per GB-month / seconds in that month)
billed seconds = max(60, ceil(termination − launch))
per arm       = Σ over every EC2 instance attributed to the arm (rule below)
```

- Attributing instances to an arm. A tag alone is not enough: the baseline instance carries the
  `RunId` of its manual run (`BASELINE_BATCH_MANUAL.md`), but the `EC2NodeClass` tags are static and
  carry no trial `RunId`. Arms never overlap: trials run one at a time (§4.1) and the next arm starts
  only after the previous cost window closed (§15.5). An instance belongs to an arm when both lists
  below name it:
  - **Claim list.** For the optimized arm, the runner records, while the arm runs, every Karpenter
    `NodeClaim` created after the arm's request, with its creation time and `providerID`. NodeClaims
    are deleted with their node, so they are recorded during the arm, not afterwards. The list keeps
    **every** instance ID recorded during the arm, including a node that was replaced or whose
    NodeClaim is already deleted. For the baseline arm, the claim list is the instance launched by the
    manual runbook, found by its `RunId` tag.
  - **EC2 list.** The P7 collector (`timeline_normalize.py`, `role_of`) lists every instance whose
    life overlaps the arm window, from the request (or the manual launch) to the close of the cost
    window. The role depends on the arm: **`batch`** (tag `karpenter.sh/nodepool`) for the optimized
    arm, **`baseline`** (tag `zero-drift.io/role=baseline`) for the manual arm.
  - The two **sets of instance IDs** are compared before any alias is made. If they are equal, the
    arm is `cost_attribution=MATCHED` and the manifest records the instance aliases of the arm in
    `arm_instance_aliases`. Otherwise the arm is `cost_attribution=UNATTRIBUTED`. That happens when
    an instance is in only one set, when it overlaps two arms, or when a node of the arm has no
    record in one of the lists. The pair stays in the ledger but gets no ratio and is not a valid H5
    pair. Item (d) counts it among the attempts with missing data. A run of `cost_calc.py` that
    succeeds is not, on its own, proof that every instance of the arm was counted.
  - Comparing the two sets handles an arm with several nodes, or with a replaced node, without a
    separate rule.
  - Raw instance IDs stay outside Git, as in P7. The comparison runs on the raw files before they are
    deleted, and evidence holds only its result and the aliases.

- On-Demand price: AWS Price List, recorded in the run manifest. Spot price: Spot price history for
  the instance type and AZ of the run, integrated as a step function over the run, never averaged.
- Launch and termination: EC2 times of that instance. A missing termination time, price or Spot
  history refuses the computation (exit 4); it is never estimated.
- Both H5 arms use this same formula. The baseline arm's instance runs from its manual launch to its
  termination after the 1,800 s idle window (§5.3).
- Reconciliation per window, not per run: computed variable compute against billed, tolerance the
  larger of 5 % and 0.02 USD; outside it, a registered cause (COST_MEASUREMENT §6). A per-run number is
  never adjusted to fit the bill. Billing not yet read is `PENDING`, never zero (§10 rule 9).
- OpenCost is allocation evidence only; it never replaces this number in H5.

### 15.3. Item (d): which H5 pairs count

- A pair counts toward the five pairs of the **primary** H5 ratio only if every batch instance of its
  optimized arm ran with capacity type `spot` (from the EC2 instance, recorded as
  `capacity_type`).
- A pair whose optimized arm fell back to On-Demand is a valid observation, not an exclusion. It is
  kept with `h5_pair_class=ON_DEMAND_FALLBACK` and shown in its own row of the cost table with its
  own ratio.
- A pair whose arm did not complete is `h5_pair_class=INCOMPLETE`. This covers a capacity failure of
  the optimized arm, which stays an included H2/H3 failure (§11.1), not a fallback. A pair whose cost
  is `UNATTRIBUTED` or missing (§15.2) is also `INCOMPLETE`. A valid Spot pair is
  `h5_pair_class=SPOT`.
- **Reserve pairs, fixed before data.** The freeze record (§12.2) lists, before the first official
  trial:
  - the five planned pairs, plus **at most three reserve pairs** (pairs 6, 7 and 8), with their run
    IDs and arm order (item (g): pairs 6 and 8 run optimized first, pair 7 baseline first);
  - the trigger: a reserve pair runs only when an earlier pair ends `ON_DEMAND_FALLBACK` or
    `INCOMPLETE`. The class is known from `capacity_type` and completion, before any ratio is
    computed. A pair's ratio never triggers a reserve pair;
  - the stop point: no pair runs once five `SPOT` pairs exist, and no pair runs after the last
    reserve pair in the freeze record.
- **Reserve pairs serve H5 only.** The optimized arm of a reserve pair uses the H2 profile, but it is
  not one of the 20 H2/H3 trials. The report shows it as a supplementary H2 observation, outside the
  H2/H3 primary sample. The 20 H2/H3 trials and the five pre-declared pairs inside them (§15.5) do
  not change.
- **Reporting.** The primary H5 ratio covers the `SPOT` pairs and is labelled "pairs completed on
  Spot". The report always shows four more numbers next to it:
  - the ratio over all pairs with complete, attributed cost (`SPOT` and `ON_DEMAND_FALLBACK`);
  - the fallback count;
  - the count of `INCOMPLETE` attempts;
  - the number of pairs run.

  If the two ratios lead to different PASS/FAIL readings, the H5 conclusion says so in words. If every
  pair in the freeze record has run and there are still fewer than five `SPOT` pairs, H5 is
  `INCONCLUSIVE`, and every number above is still reported.

### 15.4. Item (e): node scale-down end, restated without change

- `t0`: the Job's `Complete` condition time, or the locked queue-zero event (§6).
- End: the **latest** of three observations: the workload Pod object is gone (in any phase, not only
  `Succeeded`); the Node object is gone; the EC2 batch instance is in state `terminated`.
- Each observation is polled at 5 s (§6). The **EC2 observation** is the first poll that sees
  `terminated`, with the poll interval as its uncertainty. It is not the end time on its own: if the
  Pod or the Node is still present at that poll, the end waits for the last of them to be gone.
- Timeout 1,800 s, unchanged. This restates §6 in measurable terms; it adds no new condition.

### 15.5. Item (f): trials that serve several metrics

| Trial | Also serves | Declared where |
|---|---|---|
| each H1 trial | H3 (RAG reliability) | run plan |
| each H2 trial | H3 (batch reliability), node scale-down | run plan |
| each H4 trial | drift detection time and drift remediation time | run plan |
| five pre-declared H2 trials | optimized arm of the five H5 pairs; they keep the H5 timeouts (workload 2,700 s, idle and teardown 1,800 s) and the next trial waits for their cost window to close | freeze record: trial numbers |
| the five manual batch baseline runs (§5.3) | baseline arm of the five H5 pairs, and manual interaction counts | freeze record: pair mapping |

The mapping, including which H2 trial number pairs with which baseline run, is in the freeze record
before the first official trial and is never changed after a cost is seen (§7). The reserve pairs of
item (d) are in the same freeze record, with their run IDs and mapping. They serve H5 only and are
not H2/H3 trials.

### 15.6. Item (g): trial order and tenant alternation

- Official trials run one at a time (§4.1).
- RAG and batch requests alternate tenants by trial number: odd → `tenant-a`, even → `tenant-b`
  (10 and 10 of each 20). The tenant is recorded as `tenant_alias`.
- H5 pair `k`: odd `k` runs baseline then optimized, even `k` runs optimized then baseline, both arms
  in the same window (§7 "khi khả thi").
- H4 and H6 have one lab target each; no tenant.
- The run plan in the freeze record lists the run IDs of each window in order, by experiment block.
  The order is set from the pilot cycle times and never changed because of a result. A failed trial
  is followed by the next planned trial. A replacement for an excluded trial (§11.2) is appended at
  the end of the plan with a new run ID. It takes the tenant of the slot it replaces, so the included
  sample keeps 10 and 10.
- The optimized arm of reserve pair `k` (item (d)) uses `tenant-a` for odd `k` and `tenant-b` for
  even `k`.

### 15.7. Item (h): the Argo CD `t0` for H1, H2 and H3

§6 registers `t0` as the moment Argo CD **first observes** the request revision. The controller's
internal moment cannot be read from outside. This item therefore locks an approximate, observable
stand-in: the moment the revision is **first reported on the Argo CD API**. SPEC-P8 P8-T4.1 words it
the same way: "the time Argo CD first reports the target revision, read from its API".

Two times from Argo CD are not `t0`, for reasons found in the v3.5.7 source:

- `deployStartedAt` is the start of the sync, which comes later. History is written only after a
  successful sync (`controller/sync.go`, `persistRevisionHistory` under `state.Phase.Successful()`).
- `reconciledAt` is taken at the start of a reconcile pass (`now`, `controller/appcontroller.go` line
  1958). The comparison runs after it (line 2013), and the status is written last (line 2318). So
  `reconciledAt` is neither the moment the commit was seen nor the moment it appeared on the API.

- **Measurement.** From the push, the runner reads the Application that syncs `gitops/requests`
  (`zdr-requests`) every 5 s. `t0` is the time of the **first read** where `status.sync.revision`
  equals the request commit, with `t0_source=argocd_api_read`. The runner also records the time of
  the **previous read**, which still showed the old revision.
- **What the 5 s bound covers.** The revision appeared on the API between those two reads. The bound
  covers only this polling delay, which is the poll uncertainty of §6. It does not cover the time
  between the controller seeing the commit and writing the status, because nobody can observe that
  time. The report says so next to the H1/H2 numbers. The method is locked before window 03/12 and
  does not change during collection.
- **Not observed.** Suppose the reads succeed but none shows the commit within the H1/H2 timeout,
  counted from the push. Then the trial is `FAILED_TIMEOUT` and stays in the H3 sample as an included
  failure: Argo CD not seeing a pushed commit is a fault of the system under test. This is an
  explicit exception to "failure after `t0`" in §4.1, §6 and §11.1. The trial has **no latency
  `t0`** (`t0_source=none`), so it never enters a latency distribution. The push time is stored
  separately in `request_pushed_at_utc`. Only when the reads themselves failed is the start evidence
  missing, giving `EVIDENCE_PIPELINE_FAILURE` (§11.2).
- **After `t0`.** A sync error or an error condition after `t0` is an included failure (§11.1). It
  stays in the H3 denominator and is never an exclusion. A missing history entry on its own is not a
  failure: it only means the cross-check below has no data.
- **Cross-check, not `t0`.** The runner records `reconciledAt` from the first read that shows the
  commit, and for a successful sync `deployStartedAt` of the history entry for the commit (or
  `status.operationState.startedAt`). For each trial the report shows the **difference
  between the sync start and the first read** (`deployStartedAt − t0`), with its sign kept. It can be
  negative when the sync starts before the runner's read sees the revision. It is not used in any
  PASS rule.
- **Refresh, a fixed runner step.** In every official trial, right after the push, the runner
  records the push time and requests one normal refresh of the Application. It does this the same way
  every time, as part of the frozen runner. A trial then does not wait up to 3 minutes for the Git
  poll (S9). The refresh changes cycle time, not what the interval measures, because `t0` is when
  Argo CD reports the revision. It counts in `automated_actions_count`.

### 15.8. Item (i): warm-up per window

- Every window is a new cluster with cold image caches. Each window therefore starts, once the
  platform is healthy and before its first official trial, with **one declared warm-up run per
  blueprint it will measure** (RAG, batch): `official=false`, `WARMUP_NOT_OFFICIAL`, its own run ID in
  the run plan. It is never promoted to official (§4.1).
- A batch trial still gets a new node with a cold cache each time; that is part of the real H2 path
  and the warm-up does not change it.
- No warm-up for H4 and H6: no image is pulled on their measured path.
- Every manifest records `window_id` and `window_trial_position`, so a first-in-window effect can be
  shown in the report instead of argued.

### 15.9. Manifest fields added (§8)

`provider_poll_interval_s` (H4), `secret_reload_seconds` (H6, SPEC-P8 D8), `capacity_type` per
instance, `h5_pair_class` (`SPOT` | `ON_DEMAND_FALLBACK` | `INCOMPLETE`), `h5_pair_kind` (`planned` |
`reserve`), `cost_attribution` (`MATCHED` | `UNATTRIBUTED`) and `arm_instance_aliases` per arm (H5),
`tenant_alias` (already in Environment). For item (h): `t0_source` (`argocd_api_read` | `none`),
`request_pushed_at_utc`, `argocd_first_seen_read_utc` (= `t0` when present),
`argocd_previous_read_utc`, and the cross-checks `argocd_reconciled_at_utc` and
`argocd_deploy_started_at_utc`. Also `window_id`, `window_trial_position`. The P8-T4.1 manifest
writer emits them; `schema_version` is raised there.

### 15.10. Approval record

| Items | Approved by | When | Evidence |
|---|---|---|---|
| (c)–(i) | owner | 2026-12-02, about 15:15Z, before window 03/12 | Owner reply "Duyệt (c)–(i)": the reply button offered by Claude, answering "Bạn duyệt amendment 0.3.0 mục (c)–(i), gồm tối đa 3 cặp dự phòng?". Text approved: PR #126 at `3f9d652`, after Codex review rounds 1–3 (round 3 APPROVE at `68830c0`), `docs/evidence/p8/P8-T1_CODEX_REVIEW_20261202.md` |
| (a)–(b) | owner | 2026-12-07, about 05:00Z, after the spike and before the first P8-T2 C dry trial | Owner reply "Duyệt M3, poll 60 s": the reply button offered by Claude, answering "Bạn duyệt (a)–(b) với H4 = M3, poll 60 giây?", after the spike table above. Raw record outside Git (`~/zdr-p8-raw/P8-L3-20261207-01/times.txt`) |
