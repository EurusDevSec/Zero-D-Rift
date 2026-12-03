#!/usr/bin/env bash
# Local rehearsal of the recovery path (SPEC-P8 P8-T3.1), Docker only, no AWS.
#   bash experiments/recovery/rehearsal.sh
# Real image, real PostgreSQL: "old" (source), "new" (stands in for the restored
# instance; filled with pg_dump) and "other" (a database that must never be touched).
# "old" stays up and accepts connections; PASS only when the running application,
# never restarted, reports the nonce that exists only on "new".
# It proves the reconnect, guard and verifier logic. It proves nothing about RDS,
# IRSA or Secrets Manager.
set -euo pipefail
export MSYS_NO_PATHCONV=1
cd "$(dirname "$0")/../.."
PG=pgvector/pgvector:0.8.2-pg17@sha256:feb68f4f15446397d8cac7f4fe48fe4586de83160d1fc48b46283312d1a33966
IMG=ragsandbox:rehearsal N=zdr-recovery-rehearsal
SRC=zero-drift-recovery-source TRIAL=zdr-h6-20261203T000000Z-001
NONCE="$(head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n')"
PW="$(head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9')"
bad=0
ok() { echo "ok    $*"; }
wrong() { echo "WRONG $*"; bad=1; }
cleanup() { docker rm -f $N-old $N-new $N-other $N-tools $N-app >/dev/null 2>&1 || true; docker volume rm $N-sec $N-led >/dev/null 2>&1 || true; docker network rm $N >/dev/null 2>&1 || true; }
trap cleanup EXIT; cleanup

docker build -q -t "$IMG" workloads/rag-sandbox >/dev/null
docker network create $N >/dev/null
for d in old new other; do docker run -d --name $N-$d --network $N --network-alias $d -e POSTGRES_PASSWORD="$PW" "$PG" >/dev/null; done
for d in old new other; do for _ in $(seq 1 60); do docker exec $N-$d psql -h localhost -U postgres -qc 'select 1' >/dev/null 2>&1 && break; sleep 1; done; done

docker run --rm --user 0 -v $N-sec:/sec -v $N-led:/ledger -e PW="$PW" --entrypoint sh "$IMG" -c \
    'mkdir -p /sec/lab && printf "{\"username\":\"postgres\",\"password\":\"%s\"}" "$PW" > /sec/lab/master.json && chown -R 10001:10001 /sec /ledger'
hard=(--read-only --cap-drop ALL --security-opt no-new-privileges)
common=(--network $N -v $N-sec:/sec -e SECRET_BACKEND=file -e SECRET_DIR=/sec -e DB_SSLMODE=disable "${hard[@]}")
docker run -d --name $N-tools "${common[@]}" -v $N-led:/ledger -e MASTER_SECRET_ID=lab/master "$IMG" recovery writer >/dev/null
tool() { docker exec $N-tools python -m ragsandbox recovery "$@"; }
psqlx() { local d="$1"; shift; docker exec -i $N-$d psql -v ON_ERROR_STOP=1 -U postgres -qAt "$@"; }
readyz() { docker exec $N-app python -c 'import urllib.request,urllib.error
try: print(urllib.request.urlopen("http://localhost:8080/readyz",timeout=8).read().decode())
except urllib.error.HTTPError as e: print(e.read().decode())' 2>/dev/null || echo '{}'; }

tool init --host old --instance $SRC
tool reset --host old --instance $SRC --trial $TRIAL
docker run -d --name $N-app "${common[@]}" -e RECOVERY_APP=on -e BUCKET_CHECK=off -e DB_SECRET_ID=zero-drift/recovery/app "$IMG" serve >/dev/null
sleep 35
r="$(readyz)"; [[ "$r" == *'"ready": true'* && "$r" == *'"marker": null'* ]] && ok "app ready on old, no marker" || wrong "app before: $r"

# "Snapshot and restore": roles and the recovery database, copied to "new".
docker exec $N-old pg_dumpall -U postgres --roles-only | grep -v -E '(CREATE|ALTER) ROLE postgres' | psqlx new >/dev/null
docker exec $N-old pg_dump -U postgres -C recovery | psqlx new >/dev/null
sleep 12

# Wrong targets: "other" has no recovery login; then it has the login and even an
# identity row, but for another instance. Both must stop before any DROP.
psqlx other -c 'CREATE TABLE keep_me (id int); INSERT INTO keep_me VALUES (1)' >/dev/null
if tool incident --host other --instance $SRC --trial $TRIAL >/dev/null 2>&1; then wrong "incident on a database without the login"; else ok "refused: database without the recovery login"; fi
docker exec $N-old pg_dumpall -U postgres --roles-only | grep -v -E '(CREATE|ALTER) ROLE postgres' | psqlx other >/dev/null
docker exec $N-old pg_dump -U postgres -C recovery | psqlx other >/dev/null
psqlx other -d recovery -c "UPDATE recovery.recovery_identity SET instance='zero-drift-recovery-elsewhere'" >/dev/null
out="$(tool incident --host other --instance $SRC --trial $TRIAL 2>&1 || true)"
[[ "$out" == *REFUSED* ]] && ok "refused: another identity on the same login" || wrong "identity guard: $out"
n="$(psqlx other -d recovery -c "select count(*)>0 from recovery.sentinel")"; [[ "$n" == t ]] && ok "other database unchanged" || wrong "other database changed"

inc="$(tool incident --host old --instance $SRC --trial $TRIAL)"; echo "$inc"
sleep 2
r="$(readyz)"; [[ "$r" == *'"ready": false'* ]] && ok "app unhealthy after the data loss" || wrong "app after incident: $r"
started="$(docker inspect -f '{{.State.StartedAt}}' $N-app)"

tool marker --host new --instance $SRC --nonce "$NONCE"
tool switch --host new
for i in $(seq 1 30); do r="$(readyz)"; [[ "$r" == *"$NONCE"* && "$r" == *'"ready": true'* ]] && break; sleep 1; done
[[ "$r" == *"$NONCE"* ]] && ok "app reports the nonce of new after ~${i}s" || wrong "no nonce: $r"
[[ "$(docker inspect -f '{{.State.StartedAt}}' $N-app)" == "$started" ]] && ok "app not restarted" || wrong "app restarted"
psqlx old -c 'select 1' >/dev/null && ok "old still accepts connections"
ver="$(tool verify --host new --trial $TRIAL)"; echo "$ver"
[[ "$ver" == *'"checksum": "PASS"'* ]] && ok "checksum PASS" || wrong "checksum"
tool verify --host old --trial $TRIAL >/dev/null 2>&1 && wrong "verifier passes on the damaged source" || ok "verifier fails on the damaged source"
# RPO = incident time - last restored row; the dump was taken about 12 s earlier.
python -I -c '
import json, sys
from datetime import datetime as d
p = lambda t: d.fromisoformat(t.replace("Z", "+00:00"))
rpo = (p(json.loads(sys.argv[1])["t0"]) - p(json.loads(sys.argv[2])["last_restored_ts"])).total_seconds()
print(f"rpo_s={rpo:.1f}"); sys.exit(not 10 <= rpo <= 60)' "$inc" "$ver" && ok "RPO matches the dump-to-incident gap" || wrong "RPO"

# Back to the source for the next trial.
tool switch --host old >/dev/null
tool reset --host old --instance $SRC --trial ${TRIAL%1}2 >/dev/null
for i in $(seq 1 30); do r="$(readyz)"; [[ "$r" == *'"ready": true'* && "$r" == *'"marker": null'* ]] && break; sleep 1; done
[[ "$r" == *'"marker": null'* && "$r" == *'"ready": true'* ]] && ok "reset: app back on the source, no marker" || wrong "reset: $r"

# --- recover.sh end to end: real databases, a fake AWS control plane ------------
# Stub `aws` keeps trial instances and snapshots as files; "create-db-snapshot" copies
# the recovery database to "new"; stub `kubectl exec` goes to the containers above.
# No AWS or cluster call: the stubs must resolve first and the profile does not exist.
tmp="$(mktemp -d)"; bin="$tmp/bin"; mkdir -p "$bin" "$tmp/st"
export ST="$tmp/st" N
cat > "$bin/aws" <<'STUB'
#!/usr/bin/env bash
a="$*"; id="$(grep -o -E -- '--db-instance-identifier [^ ]+' <<< "$a" | cut -d' ' -f2)"
deny() { echo "An error occurred (AccessDenied) when calling" >&2; exit 254; }
db() { printf '{"DBInstanceIdentifier":"%s","DBInstanceStatus":"available","Endpoint":{"Address":"%s"},"Engine":"postgres","EngineVersion":"17.11","DBInstanceClass":"db.t4g.micro","StorageType":"gp3","AllocatedStorage":20,"DBSubnetGroup":{"DBSubnetGroupName":"g"},"VpcSecurityGroups":[{"VpcSecurityGroupId":"%s"}],"DBParameterGroups":[{"DBParameterGroupName":"p"}],"StorageEncrypted":true,"PubliclyAccessible":false,"MultiAZ":false,"BackupRetentionPeriod":0,"DeletionProtection":false,"TagList":[{"Key":"zero-drift.io/lab","Value":"recovery"}]}\n' "$@"; }
case "$a" in
    "sts get-caller-identity"*) echo 000000000000 ;;
    "sts assume-role"*) echo '{"AccessKeyId":"a","SecretAccessKey":"b","SessionToken":"c"}' ;;
    *"delete-db-instance"*) [[ "$id" == zero-drift-recovery-zdr-* ]] || deny; rm -f "$ST/db" ;;
    *"delete-db-snapshot"*) rm -f "$ST/snap" ;;
    *"create-db-snapshot"*) [[ "$id" == zero-drift-recovery-source ]] || deny
        docker exec "$N-new" psql -U postgres -qc 'DROP DATABASE IF EXISTS recovery WITH (FORCE)' >/dev/null
        docker exec "$N-old" pg_dump -U postgres -C recovery | docker exec -i "$N-new" psql -U postgres -q >/dev/null 2>&1; touch "$ST/snap" ;;
    *"restore-db-instance"*) [[ "$a" == *vpc-security-group-ids* ]] && echo sg-lab > "$ST/db" || echo sg-default > "$ST/db" ;;
    *"describe-db-snapshots"*length*) [[ -f "$ST/snap" ]] && echo 1 || echo 0 ;;
    *"describe-db-snapshots"*) [[ -f "$ST/snap" ]] && echo available || exit 254 ;;
    *"describe-db-instances"*length*) [[ -f "$ST/db" ]] && echo 1 || echo 0 ;;
    *"describe-db-instances"*) if [[ "$id" == zero-drift-recovery-source ]]; then db "$id" old sg-lab
        elif [[ -f "$ST/db" ]]; then db "$id" new "$(cat "$ST/db")"; else exit 254; fi ;;
    *) echo "stub aws: unexpected: $a" >&2; exit 99 ;;
esac
STUB
cat > "$bin/kubectl" <<'STUB'
#!/usr/bin/env bash
[[ "$1 $2 $3 $4 $5" == "--context zdr-eks -n zdr-recovery exec" ]] || { echo "stub kubectl: unexpected" >&2; exit 99; }
d="${6#deploy/recovery-}"; shift 7; exec docker exec "$N-$d" "$@"
STUB
chmod +x "$bin"/*
rec() { env PATH="$bin:$PATH" AWS_PROFILE=none-rehearsal AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null AWS_REGION=us-east-1 \
    RUN_ID=P8-L3-20261203-99 EXPIRES_AT=2026-12-03T23:00:00Z OUT="$tmp/out" GAP_S=5 bash experiments/recovery/recover.sh "$@" 2>&1; }
[[ "$(PATH="$bin:$PATH" command -v aws)" == "$bin/aws" && "$(PATH="$bin:$PATH" command -v kubectl)" == "$bin/kubectl" ]] || { echo "stubs do not resolve"; exit 1; }
T=zdr-h6-20261203T010000Z-00
out="$(printf 'incident %s1\nswitch %s1\n' $T $T | rec trial ${T}1 || true)"; echo "$out" | tail -12
[[ "$out" == *'"outcome": "PASS"'* ]] && ok "recover.sh trial PASS with two approvals" || wrong "recover.sh trial"
grep -qE '"(host|address)"|old|sg-' "$tmp/out/${T}1/events.jsonl" && wrong "events hold a host or ID" || ok "events hold no host or ID"
out="$(printf 'incident x\n' | rec trial ${T}2 || true)"; [[ "$out" == *leftovers* ]] && ok "refused: leftovers of the last trial" || wrong "leftovers: $out"
out="$(rec cleanup ${T}1 || true)"; [[ "$out" == *cleaned* ]] && ok "cleanup" || wrong "cleanup: $out"
out="$(printf 'no\n' | rec trial ${T}3 || true)"
n="$(psqlx old -d recovery -c 'select count(*)>0 from recovery.sentinel' || true)"
[[ "$out" == *"not approved"* && "$n" == t ]] && ok "no approval: stopped, nothing dropped" || wrong "approval: $out"
rec cleanup ${T}3 >/dev/null || wrong "cleanup 3"
out="$(printf 'incident %s4\nswitch %s4\n' $T $T | WRONG_SG=1 rec trial ${T}4 || true)"
[[ "$out" == *"configuration check failed, differs: security groups"* && "$out" != *'"switched"'* ]] && ok "wrong security group: stopped before the switch" || wrong "wrong SG: $out"
out="$(rec negative ${T}4 || true)"; [[ "$(grep -c '^ok' <<< "$out")" == 3 ]] && ok "shared database refused by IAM and by the workflow" || wrong "negative: $out"
rec cleanup ${T}4 >/dev/null || wrong "cleanup 4"
rm -rf "${tmp:?}/st" "${tmp:?}/bin" "${tmp:?}/out"

(( bad )) && { docker logs $N-tools 2>&1 | tail -5; echo "RESULT: FAIL"; exit 1; }
echo "RESULT: PASS (reconnect, guard and verifier logic only; nothing about RDS)"
