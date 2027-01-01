# Optional Apple accounts

Run one shared FastAPI service backed by PostgreSQL. Local checklists, text export and App Store restoration work without signing in. Apple sign-in claims early access. The first 100 distinct accounts to complete server registration receive Premium. Registration retries keep the same result. Deletion revokes Apple authorization, removes the user row and does not return a promotional place. A recreated account is a new registration. No names, email addresses, audio, photos or inspection reports belong on this service.

## Deployment

1. Use the publisher’s Apple developer team and registered native bundle ID. Enable Sign in with Apple for the App ID and create a corresponding server key. Keep the private key in a server secret mount. Never place it in the app, a support message or this repository.
2. Provision a persistent PostgreSQL database and apply schema.sql once before launch. Use an isolated database for QA and App Review testing. Never seed, reset or clone the live promotion into staging. Use a least-privilege database role and encrypted transport.
3. Install requirements.txt in an isolated Python environment. Set APPLE_BUNDLE_ID, APPLE_TEAM_ID, APPLE_KEY_ID, APPLE_KEY_FILE and ACCOUNT_DB (the PostgreSQL connection URL). Run `uvicorn main:app --host 127.0.0.1 --port 8000 --no-access-log` from Server behind an HTTPS reverse proxy. Limit request size and frequency. Do not log authorization codes, identity tokens or request bodies. Provide reviewed backup retention and deletion procedures.
4. Set Endpoint in iMetrics/AccountService.plist to the exact production HTTPS URL ending in /v1/account. Avoid redirects. An empty URL disables new purchases and Apple sign-in. The client never supplies an account identifier, counter or entitlement decision.
5. Check first registration, repeat sign-in, cancellation, offline use, credential revocation and account deletion on signed devices. Reauthenticate to delete. A purchase belongs to the App Store account and remains restorable after deleting an iMetrics account. Free access requires signing in again on a later launch.

## Neon database check

Set the connection URL in the server environment only. The Render blueprint uses ACCOUNT_DB. DATABASE_URL is also accepted when ACCOUNT_DB is empty or absent. Use one setting per service with sslmode=require, verify-ca or verify-full. Keep the URL out of the app, repository and logs.

For local development only, Server/.env.neon can contain the raw PostgreSQL URL on one line without quotes or a variable name. This file is ignored by Git and excluded from the Docker context. Keep it private. Both environment variables take precedence. Confirm the selected staging branch before running `python -B database.py --init` from Server. Initialization runs schema.sql only when both tables are absent. If either exists, it checks the existing installation without recreating a missing counter.

From Server, run `python -B database.py` with the environment set and requirements installed. This checks the schema and promotion counter in a read-only transaction without needing Apple credentials. It does not initialize tables, register a user, validate write privileges or test live sign-in. If the schema is missing, verify the intended staging branch before applying schema.sql and rerun the check. The separate /ready check also requires the Apple configuration.

## Tests

Run `python -B -m unittest -v` from Server. Install pgserver in the test environment to exercise the PostgreSQL race with an isolated temporary database. SQLite is for local tests only. API tests substitute the Apple boundary. They do not verify live Apple credentials.

## Container

From Server, run `docker build -t imetrics-account .` and configure your hosting platform to send HTTPS requests to port 8000. Apply schema.sql separately before routing traffic. The process runs as UID 10001. Give it read-only access to the mounted key file. Keep secrets out of the image. Render uses GET /health for process liveness only. Check GET /ready/database manually for a read-only schema check. Use GET /ready for account readiness. HTTP 204 means the configuration can sign a client secret and read the database schema and counter. HTTP 503 means a prerequisite is unavailable. This probe never registers a user and does not check live Apple authorization.

## Free staging setup

The root render.yaml uses a free Docker web service on the ALPHA branch with automatic deployment disabled. Use Neon Free for staging PostgreSQL, apply schema.sql and supply the TLS connection URL through ACCOUNT_DB. First check /ready/database for HTTP 204. Then add the Render secret file apple-signin.p8 and set APPLE_BUNDLE_ID, APPLE_TEAM_ID and APPLE_KEY_ID through the dashboard. Never put a live promotion database or production credentials in this staging service. The account endpoint rejects sign-in until Apple credentials are configured. Redeploy and confirm /ready returns 204 before connecting the app.

Render Free can suspend idle services. The app checks /ready before sending an Apple code. Use this configuration for validation and recheck uptime, logs, backup retention, limits and costs before production. A free Render Postgres database expires and would lose the grant counter.

From the repository root, use `python3 Tools/configure_services.py --accounts "$ACCOUNT_ORIGIN" --write` after deployment. Supply just the HTTPS origin. This enables the endpoint only when /ready responds with HTTP 204. Apple production verification and account deletion still require signed device tests.
