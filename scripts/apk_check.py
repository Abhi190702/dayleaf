"""Fail closed on identity, contents or byte changes between CI jobs."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import re
import shutil
import struct
import subprocess
import zipfile


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def digest(path):
    with path.open("rb") as data:
        return hashlib.file_digest(data, "sha256").hexdigest()


def output(*args):
    return subprocess.check_output(args, text=True).strip()


def android(tool, *args):
    suffix = ".bat" if os.name == "nt" and tool == "apksigner" else ""
    return output(Path(os.environ['ANDROID_HOME']) / "build-tools/36.0.0" / (tool + suffix), *args)


def check_elf(data, name):
    require(data[:6] == b"\x7fELF\x02\x01", f"not ELF64 {name}")
    start = struct.unpack_from("<Q", data, 32)[0]
    size, count = struct.unpack_from("<HH", data, 54)
    segments = [start + size * i for i in range(count)]
    loads = [s for s in segments if struct.unpack_from("<I", data, s)[0] == 1]
    require(loads, "missing PT_LOAD")
    return min(struct.unpack_from("<Q", data, s + 48)[0] for s in loads)


def inspect(apk, abi, package, version, certificate):
    info = android("aapt", "dump", "badging", apk)
    version_name, base = version.split("+")
    expected = int(base) + {"arm64-v8a": 2000, "x86_64": 4000}[abi]
    require(f"package: name='{package}'" in info and "application-debuggable" not in info,
            "debuggable or wrong package")
    require(f"versionName='{version_name}'" in info, "version name")
    code = int(re.search(r"versionCode='(\d+)'", info)[1])
    require(code == expected, f"unexpected effective version code {code}, expected {expected}")
    minimum = int(re.search(r"sdkVersion:'(\d+)'", info)[1])
    target = int(re.search(r"targetSdkVersion:'(\d+)'", info)[1])
    require(minimum == 26 and target >= 35, "SDK mismatch")
    tree = android("aapt", "dump", "xmltree", apk, "AndroidManifest.xml")
    require("RedirectUriReceiverActivity" not in tree and "fullBackupContent" in tree and
            "dataExtractionRules" in tree and "allowBackup" in tree, "backup or retired auth component")
    require(os.getenv("DAYLEAF_UNSHRUNK") != "true", "release shrinking disabled")
    android("zipalign", "-c", "-P", "16", "4", apk)
    signature = android("apksigner", "verify", "--verbose", "--print-certs", apk)
    certs = re.findall(r"Signer #\d+ certificate SHA-256 digest: ([a-f0-9]{64})", signature)
    require(certs == [certificate] and "Android Debug" not in signature, "unexpected signing certificate")
    sha1, = re.findall(r"Signer #\d+ certificate SHA-1 digest: ([a-f0-9]{40})", signature)
    groups, natives, unaligned = {}, {}, []
    with zipfile.ZipFile(apk) as archive:
        names = archive.namelist()
        require(len(set(names)) == len(names) and archive.testzip() is None, "invalid archive")
        require({s.split("/")[1] for s in names if s.startswith("lib/")} == {abi}, "ABI mismatch")
        require(f"lib/{abi}/libflutter.so" in names and f"lib/{abi}/libapp.so" in names, "not a Flutter release")
        require(any("litertlm" in n.lower().replace("_", "") and n.endswith(".so") for n in names), "missing runtime")
        for entry in archive.infolist():
            n = entry.filename
            require(not re.search(r'(\.(litertlm|gguf|jks|keystore|p12|pem|env|aab|apk|zip)$|google-services\.json|(^|/)(test|fixtures)/)', n, re.I), "unexpected asset " + n)
            require(entry.file_size < 300_000_000, "oversized file")
            if n.endswith((".dex", "libapp.so")):
                payload = archive.read(entry)
                require(not any(v in payload for v in (
                    b"Lnet/openid/appauth/", b"/mlkit/genai/prompt/Generation;",
                    b"api.openai.com", b"generativelanguage.googleapis.com",
                    b"BEGIN " b"PRIVATE KEY", b"sk-proj-")), "retired integration or key marker")
            if n.endswith(".so"):
                natives[n] = entry.compress_size
                if check_elf(archive.read(entry), n) < 16384:
                    unaligned.append(n)
            group = next((label for key, label in [
                (".so", "native"), (".dex", "dex"), ("fonts/", "fonts"), ("mlkit", "scanner"),
                ("flutter_assets/", "flutter"), ("res/", "resources"), (".arsc", "resources")
            ] if key in n), "other")
            groups[group] = groups.get(group, 0) + entry.compress_size
    require(not unaligned, "16 KiB ELF alignment failed " + repr(unaligned))
    print(apk.name, apk.stat().st_size, groups, "ELF below 16KiB", unaligned)
    return dict(file=apk.name, sha256=digest(apk), bytes=apk.stat().st_size,
                signer_sha256=certificate, signer_sha1=sha1, package=package, version=version_name, code=code,
                minSdk=minimum, targetSdk=target, abi=abi, debuggable=False, zipAligned16k=True,
                incompatible16k=unaligned, groups=groups, native=natives)


def settings():
    version = re.search(r"(?m)^version:\s*(\d+\.\d+\.\d+\+\d+)$",
                        Path("apps/mobile/pubspec.yaml").read_text())[1]
    tag, revision = os.environ["TAG"], os.environ["REVISION"]
    require(re.fullmatch("v" + re.escape(version.split("+")[0]) + r"-rc\.[1-9]\d*", tag), "bad preview tag")
    require(re.fullmatch("[0-9a-f]{40}", revision) and output("git", "rev-parse", "HEAD") == revision, "wrong checkout")
    require(os.environ["GITHUB_REPOSITORY"] == "Abhi190702/dayleaf", "wrong repo")
    require(os.environ["TARGETS"] in {"both", "x86_64"}, "bad target policy")
    abis = ["arm64-v8a", "x86_64"] if os.environ["TARGETS"] == "both" else ["x86_64"]
    return version, tag, revision, {f"dayleaf-{tag[1:]}-test-{abi}.apk": abi for abi in abis}


def verify(folder, create=False):
    version, tag, revision, names = settings()
    certificate = os.environ["CERTIFICATE"]
    require(re.fullmatch("[a-f0-9]{64}", certificate), "missing expected fingerprint")
    if create:
        folder.mkdir(parents=True, exist_ok=False)
        for name, abi in names.items():
            shutil.copyfile(f"apps/mobile/build/app/outputs/flutter-apk/app-{abi}-release.apk", folder / name)
    results = [inspect(folder / n, abi, "app.dayleaf.dayleaf.preview", version, certificate) for n, abi in names.items()]
    manifest = dict(tag=tag, revision=revision, channel=os.environ["DAYLEAF_CHANNEL"],
                    flutter="3.44.4", java="21", buildTools="36.0.0", runtime="LiteRT-LM 0.21.0",
                    modelSha256="2a72330b504a6596d53a2c00923c57173b10f1b83e6a541213ffec08d1fc5de8",
                    signing="temporary non-production", apks=results)
    if create:
        (folder / "build-info.json").write_text(json.dumps(manifest, indent=2) + "\n")
        notes = Path("docs/Preview.md").read_text().replace("@APK@", next(iter(names)))
        proof = ("Qwen Android inference is UNVERIFIED. Experimental device check only."
                 if os.environ["DAYLEAF_CHANNEL"] == "experimental" else
                 "Qwen offline inference tested on an Android 15 x86_64 emulator. Physical ARM64 verification outstanding.")
        (folder / "INSTALL.md").write_text(notes.replace("@PROOF@", proof))
        run = os.environ['GITHUB_RUN_ID']
        report = Path("docs/ReleaseChecks.md").read_text().replace("@REVISION@", revision).replace("@RUN@", run)
        report += "\n" + "\n".join(f"- {e['file']} · {e['bytes']} bytes · SHA-256 `{e['sha256']}`" for e in results)
        (folder / "VERIFICATION.md").write_text(report + "\n")
    require(json.loads((folder / "build-info.json").read_text()) == manifest, "manifest mismatch")
    files = set(names) | {"build-info.json", "INSTALL.md", "VERIFICATION.md"}
    sums = "".join(f"{digest(folder / f)}  {f}\n" for f in sorted(files))
    if create:
        (folder / "SHA256SUMS").write_text(sums)
    else:
        require(digest(folder / "SHA256SUMS") == os.environ["TRUSTED_SUMS"], "changed checksum list")
    require((folder / "SHA256SUMS").read_text() == sums, "changed file")
    require({f.name for f in folder.iterdir()} == files | {"SHA256SUMS"}, "unexpected files")
    return results


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("folder", type=Path)
    parser.add_argument("--create", action="store_true")
    args = parser.parse_args()
    verify(args.folder, args.create)
