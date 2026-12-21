"""Ensure the tested ABI matches the exact immutable artifact manifest."""
from pathlib import Path
import sys
import os
import json
import device as d
import android_qwen as q
from apk_check import require, digest

folder = Path(sys.argv[1])
abi = sys.argv[2]
manifest = json.loads((folder / "build-info.json").read_text())
entry, = [e for e in manifest["apks"] if e["abi"] == abi]
path = folder / entry["file"]
require(digest(path) == entry["sha256"] and entry["package"] == d.package, "wrong file")
sys.argv[1] = str(path)
abis = d.shell("getprop","ro.product.cpu.abilist").strip().split(",")
print("Device ABIs", abis)
require(abi in abis, "unsupported ABI")
if abi == "x86_64" and os.getenv("DAYLEAF_CHANNEL") == "test" and folder.name == "stage":
    q.main()
else:
    d.run()
    q.shot("installed-" + abi)
require("primaryCpuAbi=" + abi in d.shell("dumpsys","package",d.package), "installed ABI")
print(entry["file"], entry["sha256"], "installation verified")
