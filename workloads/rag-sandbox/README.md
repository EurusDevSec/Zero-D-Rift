# RAGSandbox reference workload

One image, four entry points (SPEC-P4 §1, ADR-0008, D8). DRF-45 built the
platform commands; DRF-50 added `serve`, the image and its publication.

| Command | Credential | When | Does |
|---|---|---|---|
| `python -m ragsandbox db-init` | master (RDS-managed secret) | once per window | database `rag`, pgvector, role `rag_bootstrap` (CREATEROLE, not superuser), revokes `PUBLIC` defaults, writes the bootstrap secret |
| `python -m ragsandbox bootstrap --tenant T --name N` | bootstrap | per request (Job in `zdr-platform`) | schema and login role `rag_<T>__<N>`, grants on that schema only, writes secret `zero-drift/rag/<T>/<N>`; re-run keeps the password |
| `python -m ragsandbox cleanup --tenant T --name N` | bootstrap | operator-run (D9) | drops schema (with its tables) and role, deletes the secret |
| `python -m ragsandbox serve` (image default) | sandbox | the app Deployment | HTTP on `PORT`: `/healthz`, `/readyz`, `/query` |

The platform commands print one JSON line without secret values. Exit 2 =
invalid input or configuration, 1 = other error.

## `serve`

| Path | 200 means | Otherwise |
|---|---|---|
| `/healthz` | the process answers; nothing else is checked | — |
| `/readyz` | the app queried the `vector` column of `documents` in its own schema **and** `HeadBucket` on its bucket passed | 503 with the failing layer, for example `"db": "error: OperationalError: authentication failed"` |
| `/query?v=1,0,0,0&k=3` | nearest seeded rows by L2 distance (`<->`); `v` has 4 numbers, `k` 1–10 | 400 bad input, 503 database not usable |

- On each new connection the app creates `documents (id, title, embedding vector(4))`
  in its schema if missing and inserts the 6 seed rows it lacks (advisory lock, so
  replicas do not race). No model call: the caller passes the vector (D8).
- The connection comes from the secret in `DB_SECRET_ID`. While that secret is
  missing, or after an authentication or connection error, the app reads it again
  (at most every `SECRET_RELOAD_SECONDS`) and reconnects, so a rotated password or
  a late bootstrap Job heals without a restart (also needed in P8).
- Each database call is bounded in time, whatever the failure:
  - dead network (an RDS reboot or failover drops packets): `connect_timeout` 2 s,
    `tcp_user_timeout` 3 s, TCP keepalives;
  - live but slow server, or a lock wait: the server cancels the statement after
    `statement_timeout` 2 s (set by `serve` only, not by `db-init` or `bootstrap`);
    the answer is `QueryCanceled: SQLSTATE 57014`;
  - hung server (process stopped, its kernel still ACKs TCP, so the two bounds
    above never fire): a client watchdog shuts the socket down after 2.5 s; the
    answer is `timeout: no answer from the database within 2.5 s`;
  - one connection per Pod: a request waits at most 0.5 s for it, then gets 503
    `busy: an earlier database call has not finished` instead of queueing.

  A timeout is not retried (a second wait would double the probe's wait); the
  next call reconnects. `/readyz` checks the database and the bucket in parallel,
  so it answers in about 3 s at worst for the database and about 6 s for the
  bucket (`HeadBucket` connect and read timeouts 3 s each). Use a readiness
  `timeoutSeconds` of at least 8. `smoke.sh` checks the hung case with
  `docker pause` on the database.
- `/healthz`, `/readyz` with 200 are not logged; other responses and every
  `/query` are logged as one line to stderr. No secret value is logged.
- Errors from the AWS SDK and libpq are reduced to the exception class plus a
  code: the AWS error code, the SQLSTATE, or a fixed label such as
  `authentication failed` (`src/ragsandbox/errors.py`). This applies to the HTTP
  body, the log and the platform commands' stderr. The raw text would name the
  role ARN (with the account ID) or the database host.

## Recovery lab (P8)

`recovery` (SPEC-P8 P8-T3, ADR-0011) is the database side of the data-recovery lab: `init`,
`writer`, `reset`, `incident`, `marker`, `switch`, `verify`. `serve` with `RECOVERY_APP=on`
takes host and port from its secret, reads the secret again every `SECRET_RELOAD_SECONDS`
(on the next call), drops the connection when the host changes, never creates tables, and
reports `marker` in `/readyz`. Sandboxes do not set it. Rehearsal with three real PostgreSQL
servers: `bash experiments/recovery/rehearsal.sh`.

## Environment

| Variable | Meaning | Default |
|---|---|---|
| `DB_HOST`, `DB_PORT` | endpoint from `platform-config` | —, `5432` |
| `DB_SSLMODE`, `DB_SSLROOTCERT` | TLS; `verify-*` needs the RDS CA bundle | `verify-full`; the image sets `/opt/rds/us-east-1-bundle.pem` |
| `SECRET_BACKEND` | `aws` (Secrets Manager via IRSA) or `file` (labs only) | `aws` |
| `SECRET_DIR` | root for `file` | — |
| `SECRET_TAGS` | tags on created secrets, `K=V,K=V` | — |
| `MASTER_SECRET_ID` | master secret (db-init only) | — |
| `BOOTSTRAP_SECRET_ID` | bootstrap secret | `zero-drift/rag/platform/bootstrap` |
| `MASTER_DBNAME` | database db-init connects to first | `postgres` |
| `SANDBOX_TENANT`, `SANDBOX_NAME` | instead of `--tenant`, `--name` | — |
| `DB_SECRET_ID` | sandbox secret (`serve`) | — (required) |
| `S3_BUCKET` | sandbox bucket (`serve`) | — (required unless `BUCKET_CHECK=off`) |
| `BUCKET_CHECK` | `on`, or `off` for the kind lab, which has no bucket; `/readyz` then says `"bucket": "skipped"` | `on` |
| `SECRET_RELOAD_SECONDS` | minimum gap between secret reads after a failure | `5` |
| `PORT` | HTTP port | `8080` |

Names: tenant `tenant-a` or `tenant-b`; sandbox name 1–32 chars of `[a-z0-9-]`,
letter first, letter or digit last, no `--` (`src/ragsandbox/names.py`).

## Image

`Dockerfile` (context: this directory):
- base `python:3.13-slim` pinned by digest;
- dependencies from `requirements.txt`, installed with `--require-hashes` and wheels only;
- RDS CA bundle added with `--checksum` (the build fails if AWS rotates the file);
- bytecode compiled at build time, user `10001`, so it runs with a read-only root
  filesystem and no capabilities;
- no secret, credential or endpoint in the image; everything comes from the environment.

Published by `.github/workflows/rag-sandbox-image.yml` to
`ghcr.io/eurusdevsec/zero-d-rift/rag-sandbox` on `main` only. Consumers use the
digest from the run summary (`@sha256:…`), recorded in `docs/VERSION_MATRIX.md` §8.

## Scripts

All run inside pinned images; nothing is installed on the workstation.

```bash
bash workloads/rag-sandbox/test.sh                 # unit tests
bash workloads/rag-sandbox/test.sh --integration   # plus PostgreSQL 17 + pgvector in Docker
bash workloads/rag-sandbox/smoke.sh                # build the image, run it hardened end to end
bash workloads/rag-sandbox/lock.sh                 # regenerate the hashed requirements from *.in
```

Integration and smoke need a superuser master, because pgvector 0.8.2 is not a
trusted extension. On RDS the master is `rds_superuser`.
