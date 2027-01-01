"""Enable only reachable services. Run before building an archive, never in the app."""
import argparse
import plistlib
import sys
from pathlib import Path
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, build_opener


class NoRedirects(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def verify(url, code, marker=None):
    parts = urlsplit(url)
    if parts.scheme != "https" or not parts.hostname or parts.username or parts.password or parts.query or parts.fragment:
        raise ValueError("Expected a public HTTPS URL without credentials, query or fragment")
    with build_opener(NoRedirects).open(url, timeout=90) as response:
        if response.status != code:
            raise ValueError("Unexpected service status")
        if marker and marker not in response.read(500000).decode("utf-8"):
            raise ValueError("Expected iMetrics page content missing")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--accounts", help="HTTPS account service origin")
    parser.add_argument("--website", action="store_true", help="Check the Weekend Tech privacy and support pages")
    parser.add_argument("--write", action="store_true", help="Apply validated settings to AccountService.plist")
    args = parser.parse_args()
    if not args.accounts and not args.website:
        parser.error("Choose --accounts or --website")
    config = Path(__file__).resolve().parents[1] / "iMetrics" / "AccountService.plist"
    values = plistlib.loads(config.read_bytes())
    checks = []
    if args.website:
        for name, key in [("privacy", "PrivacyURL"), ("support", "SupportURL")]:
            url = "https://weekendtech.org/imetrics/" + name + ".html"
            checks.append((url, 200, "iMetrics " + name))
            values[key] = url
    if args.accounts:
        origin = args.accounts.rstrip("/")
        if urlsplit(origin).path:
            parser.error("Supply only the service origin")
        checks.append((origin + "/ready", 204, None))
        values["Endpoint"] = origin + "/v1/account"
    failed = False
    for url, status, marker in checks:
        try:
            verify(url, status, marker)
            print("Ready", url)
        except (ValueError, OSError) as error:
            failed = True
            print("Unavailable", error, file=sys.stderr)
    if failed:
        return 1
    if args.write:
        temp = config.with_suffix(".plist.tmp")
        temp.write_bytes(plistlib.dumps(values))
        temp.replace(config)
    return 0


if __name__ == "__main__":
    sys.exit(main())
