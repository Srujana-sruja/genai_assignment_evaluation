"""Database access layer.

Routes never talk to the driver directly; they use the small `Database`
wrapper below. All SQL uses %s placeholders (parameterised queries), which
protects against SQL injection. The wrapper converts them to ? for SQLite,
which is used only by the automated test-suite.
"""
import sqlite3
from flask import g, current_app


class DBError(Exception):
    """Generic database failure (message is safe to log, not to show users)."""


class DBIntegrityError(DBError):
    """Duplicate key / foreign key violation."""


class Database:
    def __init__(self, conn, backend):
        self.conn = conn
        self.backend = backend
        if backend == "mysql":
            import mysql.connector as mc
            self._err = mc.Error
            self._integrity = mc.IntegrityError
        else:
            self._err = sqlite3.Error
            self._integrity = sqlite3.IntegrityError

    def _prep(self, sql):
        return sql.replace("%s", "?") if self.backend == "sqlite" else sql

    def query(self, sql, params=(), one=False):
        """Run a SELECT and return a list of dicts (or one dict / None)."""
        try:
            if self.backend == "mysql":
                cur = self.conn.cursor(dictionary=True)
                cur.execute(sql, params)
                rows = cur.fetchall()
                cur.close()
            else:
                cur = self.conn.execute(self._prep(sql), params)
                rows = [dict(r) for r in cur.fetchall()]
        except self._integrity as exc:
            raise DBIntegrityError(str(exc)) from exc
        except self._err as exc:
            raise DBError(str(exc)) from exc
        if one:
            return rows[0] if rows else None
        return rows

    def execute(self, sql, params=()):
        """Run INSERT/UPDATE/DELETE; returns lastrowid. Call commit() afterwards."""
        try:
            if self.backend == "mysql":
                cur = self.conn.cursor()
                cur.execute(sql, params)
                last = cur.lastrowid
                cur.close()
            else:
                cur = self.conn.execute(self._prep(sql), params)
                last = cur.lastrowid
            return last
        except self._integrity as exc:
            raise DBIntegrityError(str(exc)) from exc
        except self._err as exc:
            raise DBError(str(exc)) from exc

    def commit(self):
        self.conn.commit()

    def rollback(self):
        try:
            self.conn.rollback()
        except Exception:  # connection may already be closed
            pass

    def close(self):
        self.rollback()
        try:
            self.conn.close()
        except Exception:
            pass


def connect(cfg):
    backend = cfg["DB_BACKEND"]
    if backend == "sqlite":
        conn = sqlite3.connect(cfg["SQLITE_PATH"])
        conn.row_factory = sqlite3.Row
        conn.execute("PRAGMA foreign_keys = ON")
        return Database(conn, "sqlite")
    try:
        import mysql.connector
    except ImportError as exc:
        raise DBError("mysql-connector-python is not installed. Run: pip install -r requirements.txt") from exc
    try:
        conn = mysql.connector.connect(
            host=cfg["DB_HOST"], port=cfg["DB_PORT"], user=cfg["DB_USER"],
            password=cfg["DB_PASSWORD"], database=cfg["DB_NAME"],
            charset="utf8mb4", autocommit=False, connection_timeout=10,
        )
    except mysql.connector.Error as exc:
        raise DBError(f"Cannot connect to MySQL: {exc}") from exc
    return Database(conn, "mysql")


def get_db():
    if "db" not in g:
        g.db = connect(current_app.config)
    return g.db


def close_db(exc=None):
    db = g.pop("db", None)
    if db is not None:
        db.close()
