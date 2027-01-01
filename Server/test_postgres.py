import unittest
from concurrent.futures import ThreadPoolExecutor
from tempfile import TemporaryDirectory
from accounts import account

try:
    import pgserver
    import psycopg
except ImportError:
    pgserver = None


@unittest.skipUnless(pgserver, "Install pgserver for the isolated PostgreSQL test")
class PostgresTests(unittest.TestCase):
    def test_init_preserves_allocations_and_refuses_partial_schema(self):
        from database import initialize, check_schema
        with TemporaryDirectory() as folder, pgserver.get_server(folder) as server:
            url = server.get_uri()
            with psycopg.connect(url) as db:
                initialize(db)
                check_schema(db)
            self.assertTrue(account(url, "local-test"))
            with psycopg.connect(url) as db:
                initialize(db)
                check_schema(db)
                self.assertEqual(db.execute("SELECT issued FROM promotion").fetchone(), (1,))
                self.assertEqual(db.execute("SELECT count(*) FROM accounts").fetchone(), (1,))
            with psycopg.connect(url) as db:
                db.execute("DELETE FROM promotion")
            with psycopg.connect(url) as db:
                initialize(db)
                with self.assertRaises(ValueError):
                    check_schema(db)

    def test_first_hundred_under_contention(self):
        with TemporaryDirectory() as folder, pgserver.get_server(folder) as server:
            url = server.get_uri()
            with psycopg.connect(url) as db:
                from database import initialize
                initialize(db)
            from database import check_schema
            with psycopg.connect(url) as db:
                check_schema(db)
                self.assertEqual(db.execute("SHOW transaction_read_only").fetchone(), ("on",))
                self.assertEqual(db.execute("SELECT issued FROM promotion").fetchone(), (0,))
            users = [str(i) for i in range(125)]
            with ThreadPoolExecutor(max_workers=10) as pool:
                results = list(pool.map(lambda user: account(url, user), users + users))
            self.assertEqual(sum(results[:125]), 100)
            self.assertEqual(results[:125], results[125:])
            account(url, users[results.index(True)], delete=True)
            self.assertFalse(account(url, "new"))
