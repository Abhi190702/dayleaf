"""Install the actual APK into a fresh, disposable Android emulator and check offline use."""
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as xml

package = os.environ.get("DAYLEAF_PACKAGE", "app.dayleaf.dayleaf.dev")
if package not in {"app.dayleaf.dayleaf.preview", "app.dayleaf.dayleaf.dev", "app.dayleaf.dayleaf"}:
    raise ValueError("Unexpected test package")
component = package + "/app.dayleaf.dayleaf.MainActivity"


def adb(*args):
    return subprocess.check_output(
        ["adb", *args], text=True, encoding="utf8", errors="replace", timeout=300
    )


def shell(*args):
    return adb("shell", *args)


def nodes():
    path = "/sdcard/dayleaf-check.xml"
    try:
        result = shell("uiautomator", "dump", path)
    except subprocess.CalledProcessError:
        return []
    if "dumped to" not in result:
        return []
    raw = adb("exec-out", "cat", path)
    shell("rm", "-f", path)
    try:
        root = xml.fromstring(raw[raw.index("<?xml"):raw.index("</hierarchy>")+12])
    except (ValueError, xml.ParseError):
        return []
    return [
        ("\n".join(filter(None, (n.get("content-desc"), n.get("text"), n.get("hint"), n.get("resource-id") if n.get("resource-id", "").startswith("field-") else None))), n.get("bounds"))
        for n in root.iter("node") if n.get("package") == package
    ]


def locate(label, tap=True, scroll=False, exact=False):
    for attempt in range(14):
        controls = nodes()
        for text, bounds in controls:
            if exact and text.strip() != label:
                continue
            # Flutter may merge an accessibility progress value into the period heading.
            if not any(re.sub(r"^\d+(?:[.,]\d+)?%?,\s+", "", line.strip()).startswith(label)
                       for line in text.splitlines()):
                continue
            x, y, r, b = map(int, re.findall(r"\d+", bounds))
            # The active period is a merged read-only progress panel whose bounds
            # overlap the checklist. Tap only a different period's selector.
            if label in {"Morning","Midday","Evening"} and re.search(r"\d+ / \d+", text):
                tap = False
            if tap:
                shell("input", "tap", str((r+x)//2), str((b+y)//2))
                time.sleep(1)
            print("Tapped" if tap else "Found", label, flush=True)
            return
        if scroll and controls and attempt > 0:
            shell("input", "swipe", "360", "1200", "360", "440", "420")
        time.sleep(1)
    raise RuntimeError(f"Missing control {label}. Found {len(controls)} app nodes.")


def run():
    if not os.environ.get("GITHUB_ACTIONS") and os.environ.get("DISPOSABLE_DAYLEAF_QA") != "yes":
        raise RuntimeError("Disposable test environment required")
    if not re.fullmatch("emulator-[0-9]+", os.environ.get("ANDROID_SERIAL", "")):
        raise RuntimeError("Select a disposable emulator serial explicitly")
    if shell("getprop", "ro.kernel.qemu").strip() != "1":
        raise RuntimeError("Require a disposable Android emulator")
    if package in shell("pm", "list", "packages", package):
        raise RuntimeError("Use a fresh test emulator")
    if "Success" not in adb("install", sys.argv[1]):
        raise RuntimeError("APK install failed")
    print("Installed test APK", flush=True)
    shell("settings", "put", "system", "screen_off_timeout", "1200000")
    shell("input", "keyevent", "KEYCODE_WAKEUP")
    shell("wm", "dismiss-keyguard")
    shell("wm", "size", "720x1600")
    shell("wm", "density", "280")
    shell("svc", "wifi", "disable")
    shell("svc", "data", "disable")
    start = ("am", "start", "-W", "-n", component)
    shell(*start)
    time.sleep(5)
    locate("Use on this phone", scroll=True)
    locate("Skin", scroll=True)
    locate("Skip setup")
    locate("Build my routine", scroll=True)
    locate("Gentle cleanse", scroll=True)
    locate("Edit step", False)
    shell("input", "keyevent", "4")
    time.sleep(1)
    locate("Use this plan", scroll=True)
    locate("Today", False)
    locate("Morning", scroll=True)
    locate("0 / 3", False)
    locate("Gentle cleanse")
    locate("1 / 3", False)
    time.sleep(3)
    locate("Care")
    locate("Edit routine", False, scroll=True)
    shell("am", "force-stop", package)
    shell(*start)
    locate("Today", False)
    locate("Morning", scroll=True)
    locate("1 / 3", False)
    locate("Care")
    locate("Edit routine", False, scroll=True)
    print("Offline profile, routine editing, completion and restart passed.")


if __name__ == "__main__":
    run()
