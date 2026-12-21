"""Check package, Android OAuth signer and web OAuth client without logging client data."""
import argparse
import json
import re
from pathlib import Path


def validate(document, package, sha1):
    fingerprint = sha1.lower().replace(":", "")
    if not re.fullmatch("[a-f0-9]{40}", fingerprint):
        raise ValueError("Unexpected signer SHA-1")
    entries = [c for c in document.get("client", [])
               if c.get("client_info", {}).get("android_client_info", {}).get("package_name") == package]
    if len(entries) != 1:
        raise ValueError("A unique Android app matching the built package is required")
    oauth = entries[0].get("oauth_client", [])
    if not any(c.get("client_type") == 3 and c.get("client_id") for c in oauth):
        raise ValueError("Enable the Google provider and refresh the web OAuth client")
    if not any(c.get("client_type") == 1 and c.get("client_id") and
               c.get("android_info", {}).get("package_name") == package and
               c.get("android_info", {}).get("certificate_hash", "").lower().replace(":", "") == fingerprint
               for c in oauth):
        raise ValueError("No Android OAuth registration matches the APK signer")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("file", type=Path)
    p.add_argument("package")
    p.add_argument("sha1")
    args = p.parse_args()
    validate(json.loads(args.file.read_text(encoding="utf8")), args.package, args.sha1)
    print("Android registration matches the supplied certificate. Interactive Google login still needs a device test.")
