"""Run only against a fresh disposable emulator. Never resets an existing install."""
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as xml

package = "app.dayleaf.dayleaf.dev"


def adb(*args):
    return subprocess.check_output(["adb", *args], text=True, encoding="utf8", errors="replace")


def locate(label, tap=True):
    for _ in range(16):
        try:
            raw = adb("exec-out", "uiautomator", "dump", "/dev/tty")
            tree = xml.fromstring(raw[raw.index("<?xml"):raw.index("</hierarchy>")+12])
            for node in tree.iter("node"):
                if label in (node.get("content-desc") or node.get("text") or ""):
                    x, y, r, b = map(int, re.findall(r"\d+", node.get("bounds")))
                    if tap:
                        adb("shell", "input", "tap", str((r+x)//2), str((b+y)//2))
                        time.sleep(.75)
                    return
        except (ValueError, xml.ParseError):
            pass
        time.sleep(.75)
    raise RuntimeError("Missing control " + label)


assert adb("shell", "getprop", "ro.kernel.qemu").strip() == "1"
assert package not in adb("shell", "pm", "list", "packages", package)
assert "Success" in adb("install", sys.argv[1])
adb("shell", "svc", "wifi", "disable")
adb("shell", "svc", "data", "disable")
start = ("shell","am","start","-n",package+"/app.dayleaf.dayleaf.MainActivity")
adb(*start)
locate("Use on this phone")
locate("Skin")
locate("Skip setup")
locate("Build my routine")
locate("Gentle cleanse")
adb("shell","input","keyevent","4")
for _ in range(3):
    adb("shell","input","swipe","500","1450","500","350","350")
locate("Use this plan")
locate("Today", False)
locate("Care")
locate("Edit routine", False)
adb("shell","am","force-stop",package)
adb(*start)
locate("Today", False)
locate("Care")
locate("Edit routine", False)
print("Offline profile, plan editor and restart passed.")
