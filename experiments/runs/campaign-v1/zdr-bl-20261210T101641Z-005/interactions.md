# Phiếu baseline RAG, window P9-L3-20261210-01, n=5 (BASELINE_INTERACTION_SHEET.md). Giờ UTC; prompt của owner in giờ Sài Gòn (−7).

baseline_run_id: BL-RAG-20261210T101742Z
tenant: tenant-a
T0_utc: 2026-12-10T10:18:05Z
ready_utc: 2026-12-10T10:20:13Z
db_query_pass_utc: 2026-12-10T10:20:13Z
T1_utc: 2026-12-10T10:21:12Z
inventory_after: 0 0
result: PASS

| # | UTC | Bước runbook | Lệnh / hành động (không ID, không ARN) | interactions | commands | automated actions | wait (s) | lỗi / cách sửa |
|---:|---|---|---|---:|---:|---:|---:|---|
| 1 | 10:17:43 | 0 Biến | `cd` && `export` biến; `RUN=…; B=…; echo` | 1 | 3 | 0 | 0 | |
| 2 | 10:18:02 | 0 Biến | `cfg()` đọc 5 khoá `platform-config` vào biến, `export RUN_ID EXPIRES_AT` | 1 | 5 | 0 | 0 | |
| 3 | 10:18:05 | 1 Preflight (T0) | `T0=…`; `head-bucket` 404; `describe-secret` not found; `kubectl get` 3 NotFound | 1 | 4 | 0 | 0 | |
| 4 | 10:18:36 | 2 Nền tenant | `kubectl get ns`; đếm object nền (8); đếm ValidatingPolicy (3) | 1 | 3 | 0 | 0 | |
| 5 | 10:18:43 | 3 Bucket | `create-bucket` && `put-bucket-tagging` | 1 | 2 | 0 | 0 | |
| 6 | 10:18:54 | 4 Schema/role/secret | `kubectl apply` Job `bootstrap` (D8a) | 1 | 1 | 8 | 0 | |
| 7 | 10:19:06 | 4 Schema/role/secret | `kubectl wait` Job complete && `kubectl logs` (schema, role) | 1 | 2 | 0 | 7 | |
| 8 | 10:19:26 | 5 SA/Deployment/Service | `kubectl apply` ServiceAccount, Deployment, Service | 1 | 1 | 3 | 0 | |
| 9 | 10:20:13 | 6 Readiness + DB (TEND) | `kubectl rollout status` && `window.sh probe sandbox` 6/6 PASS; `TEND=…` | 1 | 3 | 0 | 36 | |
| 10 | 10:21:04 | 8 Dọn | `kubectl delete` deploy/svc/sa && `delete job` && `window.sh cleanup` (role, schema, secret dropped) | 1 | 3 | 0 | 48 | |
| 11 | 10:21:12 | 8 Dọn | `s3 rm` ; `delete-bucket` && `head-bucket` 404 | 1 | 3 | 0 | 0 | |
