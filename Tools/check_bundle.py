"""Check the actual archive, independently of Xcode project defaults."""
import plistlib
import subprocess
import sys
from pathlib import Path
from urllib.parse import urlsplit

mode, directory, *options = sys.argv[1:]
app = Path(directory)
failures = []


def check(ok, label):
    if not ok:
        failures.append(label)
        print("BLOCK", label)


def read(name):
    with (app / name).open("rb") as handle:
        return plistlib.load(handle)


info = read("Info.plist")
manifest = read("PrivacyInfo.xcprivacy")
service = read("AccountService.plist")
internal = mode == "internal"
check(mode in ("internal", "release"), "Unknown distribution mode")
check(manifest.get("NSPrivacyTracking") is False, "Unexpected tracking declaration")
check(set(info.get("UIDeviceFamily", [])) == {1, 2}, "Unexpected device families")
check((info.get("CFBundleDisplayName") == "iMetrics QA") == internal, "Incorrect app label")
for permission in ("Camera", "Microphone", "FaceID", "Motion", "BluetoothAlways"):
    check(bool(info.get("NS" + permission + "UsageDescription")) == internal, permission + " purpose string mismatch")
check(bool(info.get("NFCReaderUsageDescription")) == internal, "NFC purpose string mismatch")
check(not any(app.rglob("*.p8")), "Private key in app")
check(not any(app.rglob("*.storekit")), "StoreKit fixture in app")
if "--unsigned" not in options:
    result = subprocess.run(["codesign", "--verify", "--strict", str(app)])
    check(result.returncode == 0, "Signature verification failed")
    raw = subprocess.run(["codesign", "-d", "--entitlements", "-", str(app)], stdout=subprocess.PIPE)
    entitlements = plistlib.loads(raw.stdout) if raw.stdout else {}
    check(("TAG" in entitlements.get("com.apple.developer.nfc.readersession.formats", [])) == internal, "NFC entitlement mismatch")
    check("Default" in entitlements.get("com.apple.developer.applesignin", []), "Sign in with Apple entitlement missing")
check(not failures, "Archive packaging failed")
if not failures:
    print("PASS", mode, "bundle packaging")
if not internal:
    for key in ("Endpoint", "PrivacyURL", "SupportURL"):
        url = urlsplit(service.get(key, ""))
        check(url.scheme == "https" and url.hostname and not url.username and not url.password
              and not url.hostname.endswith((".invalid", ".example", ".test", ".localhost"))
              and url.hostname not in ("localhost", "example.com"), "Configure " + key)
    check("--unsigned" not in options, "Distribution signing required")
sys.exit(bool(failures))
