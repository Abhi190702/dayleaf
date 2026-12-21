"""Publish exactly the approved manifest from this run. Recheck every asset."""
import json
import os
from pathlib import Path
import subprocess

from apk_check import digest, output, require, settings, verify

repo = os.environ['GITHUB_REPOSITORY']
root = f"repos/{repo}"
folder = Path("stage")
version, tag, revision, names = settings()
preview = os.environ["DAYLEAF_CHANNEL"]
expected_title = f"Dayleaf {tag} · {preview} · temporary test signing"


def api(path, payload=None, method="POST"):
    cmd = ["gh", "api", f"{root}{path}"]
    if payload is not None:
        cmd.extend(["-X", method, "--input", "-"])
    data = subprocess.check_output(cmd, input=json.dumps(payload) if payload is not None else None, text=True)
    return json.loads(data)


def records(path):
    data = output("gh", "api", "--paginate", "--slurp", f"{root}{path}?per_page=100")
    return [record for page in json.loads(data) for record in page]


def preflight():
    meta = api("")
    require(meta["private"] and meta["full_name"] == "Abhi190702/dayleaf", "wrong visibility or repo")
    require(os.environ["GITHUB_REF"] == "refs/heads/main" and os.environ["GITHUB_SHA"] == revision, "wrong ref")
    require(api("/commits/main")["sha"] == revision, "main changed")
    require(preview in {"test", "experimental"}, "test releases only")
    require(api("/commits/" + revision)["sha"] == revision, "commit missing")
    matches = [r for r in records("/releases") if r["tag_name"] == tag]
    require(len(matches) <= 1, "multiple releases for same tag")
    if matches:
        release = matches[0]
        require(release["target_commitish"] == revision and release["name"] == expected_title and
                release["prerelease"], "unrelated existing release")
        return release
    return None


def check_tag(create=False):
    matches = [r for r in api("/git/matching-refs/tags/" + tag) if r["ref"] == "refs/tags/" + tag]
    if not matches and create:
        api("/git/refs", {"ref": "refs/tags/" + tag, "sha": revision})
    entry = api("/git/ref/tags/" + tag)["object"]
    if entry["type"] == "tag":
        entry = api("/git/tags/" + entry["sha"])["object"]
    require(entry["type"] == "commit" and entry["sha"] == revision, "tag mismatch")


def validate_assets(release):
    require(release["tag_name"] == tag and release["prerelease"] and release["target_commitish"] == revision,
            "wrong release")
    assets = {a["name"]: a for a in release["assets"]}
    require(len(assets) == len(release["assets"]) and set(assets) == {f.name for f in folder.iterdir()},
            "unexpected asset list")
    for file in folder.iterdir():
        asset = assets[file.name]
        require(asset["state"] == "uploaded" and asset["size"] == file.stat().st_size, "bad asset")
        require(asset["digest"] == "sha256:" + digest(file), "GitHub asset digest mismatch")


def publish():
    verify(folder)
    found = preflight()
    check_tag(create=found is None)
    if found is None:
        found = api("/releases", {
            "tag_name": tag, "target_commitish": revision, "name": expected_title,
            "draft": True, "prerelease": True, "make_latest": "false",
            "body": (folder / "INSTALL.md").read_text()
        })
        require(found["draft"] and found["tag_name"] == tag, "draft not created")
        subprocess.run(["gh", "release", "upload", tag, *sorted(folder.iterdir()), "--repo", repo], check=True)
    path = "/releases/" + str(found["id"])
    found = api(path)
    validate_assets(found)
    if found["draft"]:
        check_tag()
        require(api("/commits/main")["sha"] == revision, "main changed while staging")
        api(path, {"draft": False, "prerelease": True, "make_latest": "false"}, "PATCH")
    posted = api(path)
    require(not posted["draft"] and posted["published_at"], "publication incomplete")
    validate_assets(posted)
    check_tag()
    print(posted["html_url"], posted["id"])
    for asset in posted["assets"]:
        print(asset["name"], asset["browser_download_url"], asset["size"])
    download = Path("retrieved")
    download.mkdir()
    subprocess.run(["gh", "release", "download", tag, "--repo", repo, "--dir", download], check=True)
    verify(download)
    for file in folder.iterdir():
        require(digest(file) == digest(download / file.name), "post-download mismatch")


if __name__ == "__main__":
    publish()
