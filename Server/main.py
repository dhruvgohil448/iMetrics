"""Run from Server behind HTTPS. Never log request or token bodies."""
import os
import time
from pathlib import Path

import httpx
import jwt
from fastapi import FastAPI, HTTPException, Response
from pydantic import BaseModel, Field

from accounts import account
from database import check_schema, database_url

app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)
issuer = "https://appleid.apple.com"
keys = jwt.PyJWKClient(issuer + "/auth/keys", timeout=8)
client = os.getenv("APPLE_BUNDLE_ID")
database = database_url()


class Authorization(BaseModel):
    code: str = Field(min_length=1, max_length=4096)
    delete: bool = False


def credentials():
    if not client or not os.getenv("APPLE_TEAM_ID") or not os.getenv("APPLE_KEY_ID"):
        raise ValueError("Apple configuration incomplete")
    now = int(time.time())
    secret = jwt.encode(dict(iss=os.environ["APPLE_TEAM_ID"], iat=now, exp=now + 300,
                             aud=issuer, sub=client), Path(os.environ["APPLE_KEY_FILE"]).read_bytes(),
                        algorithm="ES256", headers={"kid": os.environ["APPLE_KEY_ID"]})
    return dict(client_id=client, client_secret=secret)


def verify(code, delete):
    # Exchange a fresh single-use authorization code for every sign-in or deletion.
    auth = credentials()
    with httpx.Client(timeout=10) as api:
        result = api.post(issuer + "/auth/token",
                          data=dict(auth, code=code, grant_type="authorization_code"))
        result.raise_for_status()
        tokens = result.json()
        token = tokens["id_token"]
        claims = jwt.decode(token, keys.get_signing_key_from_jwt(token).key, algorithms=["RS256"],
                            audience=client, issuer=issuer, options={"require": ["sub", "exp", "iat"]})
        subject = claims["sub"]
        if not isinstance(subject, str) or not subject:
            raise ValueError()
        if delete:
            api.post(issuer + "/auth/revoke",
                     data=dict(auth, token=tokens["refresh_token"], token_type_hint="refresh_token")).raise_for_status()
        return subject


@app.post("/v1/account")
def authorize(request: Authorization, response: Response):
    response.headers["Cache-Control"] = "no-store"
    try:
        subject = verify(request.code, request.delete)
    except (httpx.HTTPError, jwt.PyJWTError, ValueError, KeyError, OSError):
        raise HTTPException(status_code=403, detail="Apple authorization unavailable") from None
    return {"founder": account(database, subject, request.delete), "deleted": request.delete}


@app.get("/health", status_code=204)
def health():
    """Process liveness only. Frequent Render probes must not wake Neon."""
    return Response(status_code=204)


@app.get("/ready", status_code=204)
def readiness():
    """Check deployment configuration without consuming an Apple code or promo slot."""
    try:
        credentials()
    except (OSError, KeyError, ValueError, TypeError, jwt.PyJWTError):
        raise HTTPException(status_code=503, detail="Unavailable") from None
    return database_readiness()


@app.get("/ready/database", status_code=204)
def database_readiness():
    import psycopg
    try:
        with psycopg.connect(database, connect_timeout=8) as db:
            check_schema(db)
    except (OSError, KeyError, ValueError, TypeError, psycopg.Error):
        raise HTTPException(status_code=503, detail="Unavailable") from None
    return Response(status_code=204)
