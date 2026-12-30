"""One durable database per promotion. Never reset issued slots on deletion."""
import sqlite3
from contextlib import closing


def account(database, subject, delete=False):
    with closing(sqlite3.connect(database, timeout=15)) as db, db:
        db.execute("BEGIN IMMEDIATE")
        db.execute("CREATE TABLE IF NOT EXISTS accounts (subject TEXT PRIMARY KEY, founder INTEGER NOT NULL)")
        db.execute("CREATE TABLE IF NOT EXISTS promotion (id INTEGER PRIMARY KEY, issued INTEGER NOT NULL CHECK(issued BETWEEN 0 AND 100))")
        db.execute("INSERT OR IGNORE INTO promotion VALUES (1, 0)")
        if delete:
            db.execute("DELETE FROM accounts WHERE subject=?", (subject,))
            return False
        existing = db.execute("SELECT founder FROM accounts WHERE subject=?", (subject,)).fetchone()
        if existing is not None:
            return bool(existing[0])
        free = db.execute("UPDATE promotion SET issued=issued+1 WHERE id=1 AND issued<100").rowcount == 1
        db.execute("INSERT INTO accounts VALUES (?,?)", (subject, free))
        return free
