import unittest
from concurrent.futures import ThreadPoolExecutor
from tempfile import TemporaryDirectory
from accounts import account


class PromotionTests(unittest.TestCase):
    def test_race_retry_reopen_and_delete(self):
        with TemporaryDirectory() as folder:
            path = folder + "/accounts.db"
            ids = [str(i) for i in range(130)]
            with ThreadPoolExecutor(max_workers=12) as pool:
                results = list(pool.map(lambda user: account(path, user), ids + ids))
            self.assertEqual(sum(results[:130]), 100)
            self.assertEqual(results[:130], results[130:])
            founder = ids[results.index(True)]
            account(path, founder, delete=True)
            self.assertFalse(account(path, founder))
            self.assertFalse(account(path, "new"))
