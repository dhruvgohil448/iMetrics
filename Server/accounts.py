"""Serialize allocation on one counter row. Deletion never replenishes the offer."""
import sqlite3
from contextlib import closing


def account(database, subject, delete=False):
    postgres = database.startswith(("postgresql://", "postgres://"))
    if postgres:
        import psycopg
        connection = psycopg.connect(database, connect_timeout=8)
    else:
        connection = sqlite3.connect(database, timeout=15)

    with closing(connection) as db, db:
        if postgres:
            # Lock even for existing users. A concurrent retry must see the first insert.
            row = db.execute("SELECT issued FROM promotion WHERE id=1 FOR UPDATE").fetchone()
            if row is None:
                raise RuntimeError("Missing promotion counter")
        else:
            db.execute("BEGIN IMMEDIATE")
            db.execute("CREATE TABLE IF NOT EXISTS accounts (subject TEXT PRIMARY KEY, founder INTEGER NOT NULL)")
            db.execute("CREATE TABLE IF NOT EXISTS promotion (id INTEGER PRIMARY KEY, issued INTEGER NOT NULL CHECK(issued BETWEEN 0 AND 100))")
            db.execute("INSERT OR IGNORE INTO promotion VALUES (1, 0)")

        def query(sql, *params):
            return db.execute(sql.replace("?", "%s") if postgres else sql, params)

        if delete:
            query("DELETE FROM accounts WHERE subject=?", subject)
            return False
        existing = query("SELECT founder FROM accounts WHERE subject=?", subject).fetchone()
        if existing is not None:
            return bool(existing[0])
        free = db.execute("UPDATE promotion SET issued=issued+1 WHERE id=1 AND issued<100").rowcount == 1
        query("INSERT INTO accounts VALUES (?,?)", subject, int(free))
        return free
