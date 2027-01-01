"""Server-only PostgreSQL configuration and read-only deployment check."""
import argparse
import os
from pathlib import Path

import psycopg
from psycopg.conninfo import conninfo_to_dict


LOCAL_URL = Path(__file__).with_name(".env.neon")


def database_url():
    url = os.getenv("ACCOUNT_DB") or os.getenv("DATABASE_URL") or ""
    if not url and LOCAL_URL.is_file():
        url = LOCAL_URL.read_text().strip()
    if not url.startswith(("postgresql://", "postgres://")):
        raise ValueError("Set ACCOUNT_DB or DATABASE_URL to a PostgreSQL URL")
    try:
        options = conninfo_to_dict(url)
    except psycopg.Error:
        raise ValueError("Invalid PostgreSQL connection configuration") from None
    if options.get("sslmode") not in {"require", "verify-ca", "verify-full"}:
        raise ValueError("Use a PostgreSQL URL with sslmode=require or stricter")
    return url


def check_schema(db):
    db.execute("SET TRANSACTION READ ONLY")
    db.execute("SELECT subject, founder FROM accounts LIMIT 0")
    row = db.execute("SELECT issued FROM promotion WHERE id=1").fetchone()
    if not row or not isinstance(row[0], int) or not 0 <= row[0] <= 100:
        raise ValueError("Missing or invalid promotion counter")


def initialize(db):
    # Existing installations must pass the read-only check without any repairs.
    with db.transaction():
        existing = db.execute(
            "SELECT to_regclass('accounts'), to_regclass('promotion')"
        ).fetchone()
    if existing == (None, None):
        db.execute(Path(__file__).with_name("schema.sql").read_text())


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--init", action="store_true", help="Create both tables on a fresh database")
    args = parser.parse_args()
    try:
        url = database_url()
        with psycopg.connect(url, connect_timeout=10) as db:
            if args.init:
                initialize(db)
            check_schema(db)
    except (OSError, UnicodeError):
        print("Cannot read the local database settings or schema file.")
        return 1
    except ValueError as error:
        print(error)
        return 1
    except (psycopg.errors.UndefinedTable, psycopg.errors.UndefinedColumn):
        print("Account schema missing or incomplete. Check the branch and schema.sql.")
        return 1
    except psycopg.Error:
        print("PostgreSQL check failed. Check connectivity, TLS and database permissions.")
        return 1
    print("Account schema and promotion counter are readable.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
