# Phiếu baseline RAG, window P9-L3-20261210-01, n=1 (BASELINE_INTERACTION_SHEET.md). Giờ UTC; prompt của owner in giờ Sài Gòn (−7).

baseline_run_id: BL-RAG-20261210T092236Z
tenant: tenant-a
T0_utc: 2026-12-10T09:23:12Z
ready_utc: 2026-12-10T09:26:47Z
db_query_pass_utc: 2026-12-10T09:26:47Z
T1_utc: 2026-12-10T09:28:25Z
inventory_after: 0 0
result: PASS

| # | UTC | Bước runbook | Lệnh / hành động (không ID, không ARN) | interactions | commands | automated actions | wait (s) | lỗi / cách sửa |
|---:|---|---|---|---:|---:|---:|---:|---|
| 1 | 09:22:36 | 0 Biến | `cd` && `export` biến; `RUN=…; B=…; echo` | 1 | 3 | 0 | 0 | |
| 2 | 09:22:56 | 0 Biến | `cfg()` đọc 5 khoá `platform-config` vào biến, `export RUN_ID EXPIRES_AT` | 1 | 5 | 0 | 0 | |
| 3 | 09:23:12 | 1 Preflight (T0) | `T0=…`; `head-bucket` 404; `describe-secret` not found; `kubectl get` 3 NotFound | 1 | 4 | 0 | 0 | |
| 4 | 09:24:01 | 2 Nền tenant | `kubectl get ns`; đếm object nền (8); đếm ValidatingPolicy (3) | 1 | 3 | 0 | 0 | |
| 5 | 09:24:21 | 3 Bucket | `create-bucket` && `put-bucket-tagging` | 1 | 2 | 0 | 0 | |
| 6 | 09:25:01 | 4 Schema/role/secret | `kubectl apply` Job `bootstrap` (D8a) | 1 | 1 | 8 | 0 | |
| 7 | 09:25:17 | 4 Schema/role/secret | `kubectl wait` Job complete && `kubectl logs` (schema, role) | 1 | 2 | 0 | 7 | |
| 8 | 09:25:59 | 5 SA/Deployment/Service | `kubectl apply` ServiceAccount, Deployment, Service | 1 | 1 | 3 | 0 | |
| 9 | 09:26:47 | 6 Readiness + DB (TEND) | `kubectl rollout status` && `window.sh probe sandbox` 6/6 PASS; `TEND=…` | 1 | 3 | 0 | 35 | |
| 10 | 09:28:12 | 8 Dọn | `kubectl delete` deploy/svc/sa && `delete job` && `window.sh cleanup` (role, schema, secret dropped) | 1 | 3 | 0 | 47 | |
| 11 | 09:28:25 | 8 Dọn | `s3 rm` ; `delete-bucket` && `head-bucket` 404 | 1 | 3 | 0 | 0 | |
