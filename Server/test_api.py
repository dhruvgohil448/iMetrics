import os
import tempfile
import unittest
from unittest.mock import patch

from fastapi.testclient import TestClient

with patch.dict(os.environ, APPLE_BUNDLE_ID="test.bundle", ACCOUNT_DB="postgresql://test.invalid/test?sslmode=require"):
    import main


class APITests(unittest.TestCase):
    def test_staging_health_is_separate_from_apple_readiness(self):
        with TestClient(main.app) as api, patch.object(main, "client", None), patch("psycopg.connect") as connect:
            self.assertEqual(api.get("/health").status_code, 204)
            self.assertEqual(api.get("/ready").status_code, 503)
            self.assertEqual(api.post("/v1/account", json={"code": "test"}).status_code, 403)
            connect.assert_not_called()
            db = connect.return_value.__enter__.return_value
            db.execute.return_value.fetchone.return_value = (0,)
            self.assertEqual(api.get("/ready/database").status_code, 204)
            db.execute.assert_any_call("SET TRANSACTION READ ONLY")
            db.execute.return_value.fetchone.return_value = None
            self.assertEqual(api.get("/ready/database").status_code, 503)

    def test_invalid_codes_cannot_reserve_places(self):
        with TestClient(main.app) as api, patch.object(main, "verify", side_effect=ValueError), patch.object(main, "account") as db:
            self.assertEqual(api.post("/v1/account", json={"code": ""}).status_code, 422)
            response = api.post("/v1/account", json={"code": "invalid"})
            self.assertEqual(response.status_code, 403)
            db.assert_not_called()

    def test_authenticated_retry_and_delete(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(main, "database", tmp + "/test.db"), \
                patch.object(main, "verify", return_value="apple-user") as verify, TestClient(main.app) as api:
            for code in ["first", "again"]:
                response = api.post("/v1/account", json={"code": code})
                self.assertEqual(response.json(), {"founder": True, "deleted": False})
                self.assertEqual(response.headers["cache-control"], "no-store")
            response = api.post("/v1/account", json={"code": "fresh", "delete": True})
            verify.assert_called_with("fresh", True)
            self.assertEqual(response.json(), {"founder": False, "deleted": True})

    def test_exchange_requires_matching_audience_and_revokes_on_delete(self):
        import time
        from types import SimpleNamespace
        import jwt
        from cryptography.hazmat.primitives.asymmetric import rsa

        key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        now = int(time.time())
        claims = dict(iss=main.issuer, sub="test-user", exp=now + 90, iat=now)
        with patch.object(main, "credentials", return_value={"client_id": main.client}), \
                patch.object(main, "keys") as keys, patch.object(main.httpx, "Client") as client:
            keys.get_signing_key_from_jwt.return_value = SimpleNamespace(key=key.public_key())
            post = client.return_value.__enter__.return_value.post
            for audience in ["other.bundle", main.client]:
                token = jwt.encode(dict(claims, aud=audience), key, algorithm="RS256")
                post.return_value.json.return_value = {"id_token": token, "refresh_token": "only-test"}
                if audience != main.client:
                    with self.assertRaises(jwt.InvalidAudienceError):
                        main.verify("code", True)
                    self.assertEqual(post.call_count, 1)
                else:
                    self.assertEqual(main.verify("code", True), "test-user")
                    self.assertEqual(post.call_args.args[0], main.issuer + "/auth/revoke")
                    self.assertEqual(post.call_args.kwargs["data"]["token"], "only-test")

    def test_readiness_hides_configuration_errors(self):
        with TestClient(main.app) as api, patch.object(main, "credentials", side_effect=KeyError("private")):
            result = api.get("/ready")
            self.assertEqual(result.status_code, 503)
            self.assertNotIn("private", result.text)
