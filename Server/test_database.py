import os
import unittest
from unittest.mock import patch

from database import database_url


class ConfigTests(unittest.TestCase):
    @patch("database.LOCAL_URL")
    @patch.dict(os.environ, {}, clear=True)
    def test_database_url_fallback_and_precedence(self, local):
        local.is_file.return_value = False
        with self.assertRaises(ValueError):
            database_url()
        local.is_file.return_value = True
        local.read_text.return_value = "postgres://local.invalid/db?sslmode=require\n"
        self.assertEqual(database_url(), local.read_text.return_value.strip())
        os.environ["DATABASE_URL"] = "postgres://test.invalid/db?sslmode=require"
        self.assertEqual(database_url(), os.environ["DATABASE_URL"])
        os.environ["ACCOUNT_DB"] = "postgresql://other.invalid/db?sslmode=verify-full"
        self.assertEqual(database_url(), os.environ["ACCOUNT_DB"])

    def test_invalid_settings_do_not_echo_passwords(self):
        for suffix in ["", "?sslmode=disable", "?unknown_param=invalid"]:
            with patch.dict(os.environ, ACCOUNT_DB="postgres://user:secret@test.invalid/db" + suffix):
                with self.assertRaises(ValueError) as error:
                    database_url()
                self.assertNotIn("secret", str(error.exception))
