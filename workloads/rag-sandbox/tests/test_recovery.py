"""Recovery lab (SPEC-P8 P8-T3.1): secret-following app, hash chain, writer, guards."""

import contextlib

import pytest
from psycopg import errors

from ragsandbox import recovery as rc
from ragsandbox import serve as sv
from ragsandbox.db import Endpoint
from ragsandbox.names import RECOVERY_SECRET
from ragsandbox.secretstore import FileSecretStore

TRIAL = "zdr-h6-20261204T010203Z-001"
SOURCE = "zero-drift-recovery-source"
ENV = {"DB_SSLMODE": "disable"}
SECRET = {"engine": "postgres", "host": "old", "port": 5432, "dbname": "recovery",
          "username": "recovery_app", "password": "p"}


class Result:
    def __init__(self, *rows):
        self.rows = list(rows)

    def fetchone(self):
        return self.rows[0] if self.rows else None

    def fetchall(self):
        return self.rows


class Conn:
    """One database per host; remembers every statement it ran."""

    def __init__(self, db):
        self.db, self.closed = db, False

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.closed = True

    def close(self):
        self.closed = True

    @contextlib.contextmanager
    def transaction(self):
        yield

    def execute(self, query, params=None):
        text = query if isinstance(query, str) else query.as_string(None)
        self.db["ran"].append(text)
        if text.startswith("SELECT current_user, current_database"):
            return Result(self.db.get("who", ("recovery_app", "recovery", "recovery")))
        if text.startswith("SELECT current_user"):
            return Result(("recovery_app", "recovery"))
        if "to_regclass('recovery_identity')" in text:
            return Result((self.db.get("identity") is not None,))
        if "FROM recovery_identity" in text:
            return Result((self.db["identity"],))
        if "to_regclass('recovery_marker')" in text:
            return Result((self.db.get("nonce") is not None,))
        if "FROM recovery_marker" in text:
            return Result((self.db["nonce"],))
        if "to_regclass('sentinel')" in text:
            return Result((False,))
        if "information_schema.columns" in text:
            return Result(("recovery", 1))
        if text.startswith("SELECT id, title"):
            return Result((1, "x", 0.0))
        if text.startswith("INSERT INTO sentinel") and self.db.get("dropped"):
            raise errors.UndefinedTable("gone")
        return Result()


class Cluster:
    def __init__(self, **dbs):
        self.dbs = {name: {"ran": [], **db} for name, db in dbs.items()}
        self.opened = []

    def connect(self, endpoint, credential, dbname, *, autocommit=False, **options):
        self.opened.append(endpoint.host)
        return Conn(self.dbs[endpoint.host])


@pytest.fixture
def store(tmp_path):
    s = FileSecretStore(tmp_path / "secrets")
    s.create(RECOVERY_SECRET, SECRET)
    return s


def started_ledger(tmp_path, rows=rc.MIN_LEDGER_ROWS):
    ledger, previous = rc.Ledger(tmp_path), rc.genesis(TRIAL)
    for seq in range(1, rows + 1):
        ts = f"2026-12-04T01:02:{seq % 60:02d}.000Z"
        previous = rc.chain_hash(previous, seq, ts)
        ledger.append(TRIAL, {"seq": seq, "ts": ts, "hash": previous})
    ledger.set_current({"trial": TRIAL, "host": "old", "instance": SOURCE})
    return ledger


# --- application (D8) ---------------------------------------------------------


class Clock:
    now = 100.0

    def __call__(self):
        return self.now


def recovery_db(store, cluster, clock):
    return sv.Database(Endpoint("from-secret", 5432, "disable", None), store, RECOVERY_SECRET,
                       connect_fn=cluster.connect, reload_seconds=5.0, clock=clock,
                       expect=("recovery_app", "recovery"), follow_secret=True)


def test_app_follows_a_changed_host_without_an_error(store):
    cluster, clock = Cluster(old={}, new={"nonce": "n1"}), Clock()
    app = sv.App(recovery_db(store, cluster, clock), sv.Bucket(None))
    assert app.readyz()[1]["marker"] is None
    rc.switch(store, "new")
    assert app.readyz()[1]["marker"] is None  # not due: still the old connection
    clock.now += 5
    status, body = app.readyz()
    assert status == 200 and body["marker"] == "n1"
    assert cluster.opened == ["old", "new"]


def test_app_keeps_its_connection_when_the_host_is_unchanged(store):
    cluster, clock = Cluster(old={}), Clock()
    db = recovery_db(store, cluster, clock)
    for _ in range(3):
        db.run(sv.check_recovery)
        clock.now += 5
    assert cluster.opened == ["old"] and db.secret_reads == 3


def test_app_keeps_its_connection_when_the_secret_cannot_be_read(store):
    cluster, clock = Cluster(old={}), Clock()
    db = recovery_db(store, cluster, clock)
    db.run(sv.check_recovery)
    db.store = type("Down", (), {"get": lambda self, name: (_ for _ in ()).throw(RuntimeError("x"))})()
    clock.now += 5
    assert db.run(sv.check_recovery)["schema"] == "recovery"
    assert cluster.opened == ["old"]


def test_recovery_app_never_seeds(store):
    cluster = Cluster(old={})
    recovery_db(store, cluster, Clock()).run(sv.check_recovery)
    assert not [q for q in cluster.dbs["old"]["ran"] if q.startswith(("CREATE", "INSERT"))]


def test_recovery_mode_needs_its_own_secret():
    env = {"RECOVERY_APP": "on", "BUCKET_CHECK": "off", "DB_SSLMODE": "disable",
           "DB_SECRET_ID": "zero-drift/rag/tenant-a/s1", "SECRET_BACKEND": "file", "SECRET_DIR": "/x"}
    with pytest.raises(sv.ConfigError):
        sv.app_from_env(env)
    assert sv.app_from_env({**env, "DB_SECRET_ID": RECOVERY_SECRET}).db.follow_secret is True


# --- chain and verifier --------------------------------------------------------


def as_rows(ledger):
    return [(e["seq"], e["ts"], e["hash"]) for e in ledger.read(TRIAL)]


def test_verifier_accepts_a_prefix_and_reports_the_last_row(tmp_path):
    ledger = started_ledger(tmp_path)
    rows = as_rows(ledger)[:20]
    out = rc.compare(TRIAL, rows, ledger.read(TRIAL))
    assert out["checksum"] == "PASS" and out["rows"] == 20 and out["last_restored_ts"] == rows[-1][1]


@pytest.mark.parametrize("break_rows", [
    lambda r: [],
    lambda r: r[:5] + r[6:],
    lambda r: r[:5] + [(6, "2026-12-04T09:09:09.000Z", r[5][2])] + r[6:],
    lambda r: r + [(31, "2026-12-04T09:09:09.000Z",
                    rc.chain_hash(r[-1][2], 31, "2026-12-04T09:09:09.000Z"))],
], ids=["empty", "gap", "changed-row", "row-not-in-ledger"])
def test_verifier_fails(tmp_path, break_rows):
    ledger = started_ledger(tmp_path)
    assert rc.compare(TRIAL, break_rows(as_rows(ledger)), ledger.read(TRIAL))["checksum"] == "FAIL"


def test_verifier_fails_on_rows_of_another_trial(tmp_path):
    ledger = started_ledger(tmp_path)
    other = TRIAL.replace("-001", "-002")
    assert rc.compare(other, as_rows(ledger), ledger.read(TRIAL))["chain_valid"] is False


def test_writer_stops_at_the_incident_and_ledger_matches(tmp_path, store):
    cluster = Cluster(old={})
    ledger = rc.Ledger(tmp_path)
    ledger.set_current({"trial": TRIAL, "host": "old", "instance": SOURCE})
    logs = []
    w = rc.Writer(ENV, store, ledger, cluster.connect, log=logs.append)
    for _ in range(3):
        w.tick()
    cluster.dbs["old"]["dropped"] = True
    w.tick()
    w.tick()
    assert w.stopped and len(logs) == 2
    assert rc.compare(TRIAL, as_rows(ledger), ledger.read(TRIAL))["checksum"] == "PASS"
    assert len(ledger.read(TRIAL)) == 3


# --- wrong-target guards (D6): nothing may be dropped ----------------------------


def drops(cluster):
    return [q for db in cluster.dbs.values() for q in db["ran"] if q.startswith("DROP")]


def test_incident_drops_only_on_the_checked_source(tmp_path, store):
    cluster = Cluster(old={"identity": SOURCE})
    out = rc.incident(ENV, store, started_ledger(tmp_path), "old", SOURCE, TRIAL, cluster.connect)
    assert out["t0"] and len(drops(cluster)) == 2


@pytest.mark.parametrize("db", [
    {"identity": None},
    {"identity": "zero-drift-recovery-other"},
    {"identity": SOURCE, "who": ("rag_bootstrap", "rag", "public")},
], ids=["no-identity-table", "another-identity", "another-login"])
def test_incident_refuses_another_database_before_drop(tmp_path, store, db):
    cluster = Cluster(old=db)
    with pytest.raises(rc.Refused):
        rc.incident(ENV, store, started_ledger(tmp_path), "old", SOURCE, TRIAL, cluster.connect)
    assert drops(cluster) == []


@pytest.mark.parametrize("instance", ["zero-drift-rag", "", "x"])
def test_shared_database_name_is_refused(tmp_path, store, instance):
    cluster = Cluster(old={"identity": instance})
    ledger = started_ledger(tmp_path)
    ledger.set_current({"trial": TRIAL, "host": "old", "instance": instance})
    with pytest.raises(rc.Refused):
        rc.incident(ENV, store, ledger, "old", instance, TRIAL, cluster.connect)
    assert drops(cluster) == []


def test_incident_needs_a_running_ledger(tmp_path, store):
    cluster = Cluster(old={"identity": SOURCE})
    with pytest.raises(rc.Refused):
        rc.incident(ENV, store, started_ledger(tmp_path, rows=5), "old", SOURCE, TRIAL, cluster.connect)
    assert cluster.opened == []


def test_marker_refuses_the_host_in_use(store):
    with pytest.raises(rc.Refused):
        rc.marker(ENV, store, "old", SOURCE, "a" * 32, Cluster(old={"identity": SOURCE}).connect)


def test_switch_changes_only_the_host(store):
    assert rc.switch(store, "new")["host_changed"] is True
    assert store.get(RECOVERY_SECRET) == {**SECRET, "host": "new"}
    assert rc.switch(store, "new")["host_changed"] is False
