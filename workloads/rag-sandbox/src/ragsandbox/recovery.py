"""``recovery``: database side of the P8 data-recovery lab (SPEC-P8 P8-T3, ADR-0011).

Runs in the ``recovery-tools`` Pod, because the database is private. The laptop
script ``experiments/recovery/recover.sh`` owns the AWS side (snapshot, restore) and
calls these subcommands with ``kubectl exec``:

  init      master credential, once per window: database, recovery-only login,
            identity row, application secret
  writer    long-running: one sentinel row per second, the same values in a ledger
            file outside the database
  reset     new trial: recreate the tables on the source, start a new ledger
  incident  the controlled data loss: DROP on the checked source only
  marker    write the trial nonce on the restored instance
  switch    change only the host in the application secret
  verify    restored rows are a prefix of the ledger and the hash chain is valid

Wrong-target guard (D6). SQL is invisible to IAM, so every destructive call opens
its connection with the recovery-only login, which the shared database does not
have, and reads the identity row on that same connection right before it changes
anything. The host always comes from the caller's describe result, never from the
secret. Output: one JSON line, no host, no secret value.
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Callable, Iterable, Mapping

from psycopg import errors, sql

from . import statements as st
from .db import FAST_FAIL, Endpoint, connect, endpoint_from_env, new_password
from .names import RECOVERY_DATABASE, RECOVERY_ROLE, RECOVERY_SCHEMA, RECOVERY_SECRET
from .secretstore import SecretStore, get_or_create, require

TRIAL_RE = re.compile(r"^zdr-h6-[0-9]{8}T[0-9]{6}Z-[0-9]{3}$")
SOURCE_RE = re.compile(r"^zero-drift-recovery-[a-z0-9-]{1,40}$")
MIN_LEDGER_ROWS = 30
TABLES = ("sentinel", "documents", "recovery_marker")

ROLE_SPEC = st.RoleSpec(RECOVERY_ROLE, createrole=False, connection_limit=10)
_IDENTITY_TABLE = sql.SQL(
    "CREATE TABLE IF NOT EXISTS {}.recovery_identity (instance text PRIMARY KEY)"
).format(sql.Identifier(RECOVERY_SCHEMA))
_CREATE_SENTINEL = sql.SQL(
    "CREATE TABLE sentinel (seq integer PRIMARY KEY, ts text NOT NULL, hash text NOT NULL)"
)
_INSERT = sql.SQL("INSERT INTO sentinel (seq, ts, hash) VALUES (%s, %s, %s) ON CONFLICT (seq) DO NOTHING")


class Refused(RuntimeError):
    """A guard stopped the command before it changed anything."""


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")


def check_trial(trial: str) -> str:
    if not TRIAL_RE.fullmatch(trial or ""):
        raise Refused("trial must look like zdr-h6-<UTC>-<seq>")
    return trial


# --- sentinel chain ----------------------------------------------------------


def chain_hash(previous: str, seq: int, ts: str) -> str:
    return hashlib.sha256(f"{previous}|{seq}|{ts}".encode()).hexdigest()


def genesis(trial: str) -> str:
    return hashlib.sha256(trial.encode()).hexdigest()


def compare(trial: str, rows: Iterable[tuple], ledger: list[dict]) -> dict:
    """Restored rows against the ledger. PASS needs at least one row, sequence
    1..n without a gap, a valid chain and every row equal to its ledger line."""
    rows = [(int(r[0]), str(r[1]), str(r[2])) for r in rows]
    previous, chain, prefix = genesis(trial), True, len(rows) <= len(ledger)
    for i, (seq, ts, digest) in enumerate(rows):
        if seq != i + 1 or digest != chain_hash(previous, seq, ts):
            chain = False
        if prefix and (ledger[i]["seq"], ledger[i]["ts"], ledger[i]["hash"]) != (seq, ts, digest):
            prefix = False
        previous = digest
    ok = bool(rows) and chain and prefix
    return {
        "checksum": "PASS" if ok else "FAIL",
        "rows": len(rows),
        "ledger_rows": len(ledger),
        "chain_valid": chain,
        "prefix_of_ledger": prefix,
        "last_restored_ts": rows[-1][1] if rows else None,
    }


# --- ledger files (outside the database) --------------------------------------


class Ledger:
    def __init__(self, root: str | os.PathLike[str]):
        self.root = Path(root)

    def current(self) -> dict | None:
        try:
            return json.loads((self.root / "current.json").read_text(encoding="utf-8"))
        except FileNotFoundError:
            return None

    def set_current(self, value: dict) -> None:
        tmp = self.root / "current.new"
        tmp.write_text(json.dumps(value), encoding="utf-8")
        os.replace(tmp, self.root / "current.json")

    def read(self, trial: str) -> list[dict]:
        try:
            text = (self.root / f"{check_trial(trial)}.jsonl").read_text(encoding="utf-8")
        except FileNotFoundError:
            return []
        return [json.loads(line) for line in text.splitlines() if line]

    def append(self, trial: str, entry: dict) -> None:
        with open(self.root / f"{trial}.jsonl", "a", encoding="utf-8") as fh:
            fh.write(json.dumps(entry) + "\n")
            fh.flush()
            os.fsync(fh.fileno())


def ledger_from_env(env: Mapping[str, str]) -> Ledger:
    return Ledger(env.get("LEDGER_DIR", "/ledger"))


# --- connections --------------------------------------------------------------


def endpoint(env: Mapping[str, str], host: str) -> Endpoint:
    if not host:
        raise Refused("no host given (it must come from the describe result)")
    return endpoint_from_env({**env, "DB_HOST": host, "DB_PORT": env.get("DB_PORT", "5432")})


def open_login(env, store: SecretStore, host: str, connect_fn=connect):
    """Recovery-only login on ``host``. The secret gives user and password only."""
    credential = require(store, RECOVERY_SECRET)
    if credential["username"] != RECOVERY_ROLE:
        raise Refused("the recovery secret holds another login")
    return connect_fn(endpoint(env, host), credential, RECOVERY_DATABASE, autocommit=True, **FAST_FAIL)


def check_identity(conn, instance: str) -> None:
    """Last check before a change, on the connection that will make it."""
    if not SOURCE_RE.fullmatch(instance or ""):
        raise Refused("instance name is outside the recovery prefix")
    who = conn.execute("SELECT current_user, current_database(), current_schema()").fetchone()
    if tuple(who) != (RECOVERY_ROLE, RECOVERY_DATABASE, RECOVERY_SCHEMA):
        raise Refused("connected with another login, database or schema")
    present = conn.execute("SELECT to_regclass('recovery_identity') IS NOT NULL").fetchone()[0]
    rows = conn.execute("SELECT instance FROM recovery_identity").fetchall() if present else []
    if [r[0] for r in rows] != [instance]:
        raise Refused("identity row does not match the checked instance")


# --- commands -----------------------------------------------------------------


def init(env, store: SecretStore, host: str, instance: str, connect_fn=connect) -> dict:
    if not SOURCE_RE.fullmatch(instance or ""):
        raise Refused("instance name is outside the recovery prefix")
    target = endpoint(env, host)
    master = require(store, env.get("MASTER_SECRET_ID") or "", label="master secret")
    secret, created = get_or_create(
        store,
        RECOVERY_SECRET,
        lambda: {
            "engine": "postgres",
            "host": target.host,
            "port": target.port,
            "dbname": RECOVERY_DATABASE,
            "username": RECOVERY_ROLE,
            "password": new_password(),
        },
    )
    with connect_fn(target, master, env.get("MASTER_DBNAME", "postgres"), autocommit=True) as conn:
        if conn.execute(st.DATABASE_EXISTS, (RECOVERY_DATABASE,)).fetchone() is None:
            conn.execute(st.create_database(RECOVERY_DATABASE))
        exists = conn.execute(st.ROLE_EXISTS, (RECOVERY_ROLE,)).fetchone() is not None
        for stmt in st.plan_role(ROLE_SPEC, secret["password"], role_exists=exists, secret_created=created):
            conn.execute(stmt)
        conn.execute(
            sql.SQL("REVOKE ALL ON DATABASE {} FROM PUBLIC").format(sql.Identifier(RECOVERY_DATABASE))
        )
    with connect_fn(target, master, RECOVERY_DATABASE) as conn:
        for stmt in st.database_setup():
            conn.execute(stmt)
        for stmt in st.sandbox_grants(RECOVERY_DATABASE, RECOVERY_SCHEMA, RECOVERY_ROLE):
            conn.execute(stmt)
        conn.execute(_IDENTITY_TABLE)
        # Owned by the master: the recovery login can read it, never change it.
        conn.execute(
            sql.SQL("GRANT SELECT ON {}.recovery_identity TO {}").format(
                sql.Identifier(RECOVERY_SCHEMA), sql.Identifier(RECOVERY_ROLE)
            )
        )
        conn.execute(
            sql.SQL("INSERT INTO {}.recovery_identity VALUES (%s) ON CONFLICT DO NOTHING").format(
                sql.Identifier(RECOVERY_SCHEMA)
            ),
            (instance,),
        )
    return {"command": "init", "role_created": not exists, "secret_created": created}


def reset(env, store, ledger: Ledger, host: str, instance: str, trial: str, connect_fn=connect) -> dict:
    from .serve import ensure_seed

    check_trial(trial)
    if ledger.read(trial):
        raise Refused("this trial ID already has a ledger")
    with open_login(env, store, host, connect_fn) as conn:
        check_identity(conn, instance)
        with conn.transaction():
            for table in TABLES:
                conn.execute(sql.SQL("DROP TABLE IF EXISTS {}").format(sql.Identifier(table)))
            conn.execute(_CREATE_SENTINEL)
        ensure_seed(conn)
    ledger.set_current({"trial": trial, "host": host, "instance": instance})
    return {"command": "reset", "trial": trial, "utc": utc_now()}


def incident(env, store, ledger: Ledger, host: str, instance: str, trial: str, connect_fn=connect) -> dict:
    """``t0`` is the time after COMMIT returned: the loss is acknowledged by SQL."""
    check_trial(trial)
    current = ledger.current() or {}
    if (current.get("trial"), current.get("instance")) != (trial, instance):
        raise Refused("the writer is not running for this trial and instance")
    rows = len(ledger.read(trial))
    if rows < MIN_LEDGER_ROWS:
        raise Refused(f"ledger has {rows} rows, need {MIN_LEDGER_ROWS}")
    with open_login(env, store, host, connect_fn) as conn:
        with conn.transaction():
            check_identity(conn, instance)
            for table in ("sentinel", "documents"):
                conn.execute(sql.SQL("DROP TABLE {}").format(sql.Identifier(table)))
        t0 = utc_now()
        left = conn.execute("SELECT to_regclass('sentinel') IS NOT NULL").fetchone()[0]
    if left:
        raise RuntimeError("sentinel still exists after DROP")
    return {"command": "incident", "trial": trial, "t0": t0, "ledger_rows": rows}


def marker(env, store, host: str, instance: str, nonce: str, connect_fn=connect) -> dict:
    """The nonce exists only on the restored instance, so the source host is refused."""
    if not re.fullmatch(r"[0-9a-f]{32}", nonce or ""):
        raise Refused("nonce must be 32 hex characters")
    if require(store, RECOVERY_SECRET).get("host") == host:
        raise Refused("this host is the one the application uses now, not the restored one")
    with open_login(env, store, host, connect_fn) as conn:
        check_identity(conn, instance)  # copied from the source by the restore
        with conn.transaction():
            conn.execute("DROP TABLE IF EXISTS recovery_marker")
            conn.execute("CREATE TABLE recovery_marker (nonce text PRIMARY KEY)")
            conn.execute("INSERT INTO recovery_marker VALUES (%s)", (nonce,))
    return {"command": "marker", "utc": utc_now()}


def switch(store: SecretStore, host: str) -> dict:
    """Change only the host. Everything else in the secret stays as it is."""
    if not host:
        raise Refused("no host given")
    value = require(store, RECOVERY_SECRET)
    changed = value.get("host") != host
    if changed:
        store.update(RECOVERY_SECRET, {**value, "host": host})
        for _ in range(20):  # Secrets Manager reads may lag a write
            if (store.get(RECOVERY_SECRET) or {}).get("host") == host:
                break
            time.sleep(0.5)
        else:
            raise RuntimeError("the secret does not show the new host after 10 s")
    return {"command": "switch", "host_changed": changed, "utc": utc_now()}


def verify(env, store, ledger: Ledger, host: str, trial: str, connect_fn=connect) -> dict:
    check_trial(trial)
    with open_login(env, store, host, connect_fn) as conn:
        rows = conn.execute("SELECT seq, ts, hash FROM sentinel ORDER BY seq").fetchall()
    return {"command": "verify", "trial": trial, "utc": utc_now(), **compare(trial, rows, ledger.read(trial))}


class Writer:
    """One row per second. A row keeps its values until the database confirms it and
    only then enters the ledger, so an unclear commit can never fork the two."""

    def __init__(self, env, store, ledger: Ledger, connect_fn=connect, log: Callable[[str], None] = print):
        self.env, self.store, self.ledger, self.connect_fn, self.log = env, store, ledger, connect_fn, log
        self.trial: str | None = None
        self.stopped = False
        self._conn = None
        self._pending: dict | None = None
        self._seq, self._previous = 0, ""

    def _drop(self) -> None:
        if self._conn is not None:
            try:
                self._conn.close()
            except Exception:
                pass
        self._conn = None

    def _start(self, trial: str) -> None:
        self._drop()
        lines = self.ledger.read(trial)
        self.trial, self.stopped, self._pending = trial, False, None
        self._seq = lines[-1]["seq"] if lines else 0
        self._previous = lines[-1]["hash"] if lines else genesis(trial)
        self.log(json.dumps({"writer": "started", "trial": trial, "utc": utc_now()}))

    def tick(self) -> None:
        current = self.ledger.current()
        if current is None:
            return
        if current["trial"] != self.trial:
            self._start(current["trial"])
        if self.stopped:
            return
        if self._pending is None:
            seq, ts = self._seq + 1, utc_now()
            self._pending = {"seq": seq, "ts": ts, "hash": chain_hash(self._previous, seq, ts)}
        row = self._pending
        try:
            if self._conn is None:
                self._conn = open_login(self.env, self.store, current["host"], self.connect_fn)
            self._conn.execute(_INSERT, (row["seq"], row["ts"], row["hash"]))
        except errors.UndefinedTable:  # the incident: stop, never recreate the table
            self._drop()
            self.stopped = True
            self.log(json.dumps({"writer": "stopped", "trial": self.trial, "utc": utc_now()}))
            return
        except Exception as exc:
            self._drop()
            self.log(json.dumps({"writer": "retry", "error": type(exc).__name__, "utc": utc_now()}))
            return
        self.ledger.append(self.trial, row)
        self._seq, self._previous, self._pending = row["seq"], row["hash"], None

    def run(self, stop: Callable[[], bool] = lambda: False) -> None:
        while not stop():
            started = time.monotonic()
            self.tick()
            time.sleep(max(0.0, 1.0 - (time.monotonic() - started)))


def add_parser(sub) -> None:
    p = sub.add_parser("recovery", help="P8 data-recovery lab (recovery.py)")
    p.add_argument("action", choices=("init", "writer", "reset", "incident", "marker", "switch", "verify"))
    for name in ("host", "instance", "trial", "nonce"):
        p.add_argument(f"--{name}", default="")


def main(args, env, store: SecretStore) -> dict:
    ledger = ledger_from_env(env)
    if args.action == "init":
        return init(env, store, args.host, args.instance)
    if args.action == "reset":
        return reset(env, store, ledger, args.host, args.instance, args.trial)
    if args.action == "incident":
        return incident(env, store, ledger, args.host, args.instance, args.trial)
    if args.action == "marker":
        return marker(env, store, args.host, args.instance, args.nonce)
    if args.action == "switch":
        return switch(store, args.host)
    if args.action == "verify":
        return verify(env, store, ledger, args.host, args.trial)
    Writer(env, store, ledger).run()
    return {"command": "writer"}
