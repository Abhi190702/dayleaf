"""Exercise only synthetic data on a fresh Actions virtual device."""
import os
from pathlib import Path
import re
import subprocess
import time
import xml.etree.ElementTree as ET
import device as d


def visible():
    return [s for s, _ in d.nodes() if s]


def shot(name):
    if os.getenv("GITHUB_ACTIONS") != "true":
        raise RuntimeError("Synthetic CI only")
    Path("qa").mkdir(exist_ok=True)
    out = subprocess.check_output(["adb", "exec-out", "screencap", "-p"], timeout=30)
    (Path("qa") / f"{name}.png").write_bytes(out)
    # FLAG_SECURE can redact pixels. Retain the synthetic accessibility text too.
    (Path("qa") / f"{name}.txt").write_text("\n".join(visible()), encoding="utf-8")


def until(predicate, timeout=540):
    end = time.monotonic()+timeout
    while time.monotonic() < end:
        texts = visible()
        if predicate(texts):
            return texts
        if any(" · failed" in s or "could not finish" in s or "Interrupted" in s for s in texts):
            raise RuntimeError("Local inference or installation failed: " + repr(texts)[:650])
        time.sleep(1)
    raise RuntimeError("Timed out. Last QA screen " + repr(visible())[:650])


def measure_storage(label):
    # Settings reports per-app size without any access to private app files.
    d.shell("am", "start", "-W", "-a", "android.settings.APPLICATION_DETAILS_SETTINGS",
            "-d", "package:" + d.package)
    try:
        for _ in range(4):
            time.sleep(2)
            path = "/sdcard/qa-storage.xml"
            if "dumped to" not in d.shell("uiautomator", "dump", path):
                continue
            raw = d.adb("exec-out", "cat", path)
            d.shell("rm", "-f", path)
            root = ET.fromstring(raw[raw.index("<?xml"):raw.index("</hierarchy>")+12])
            values = [n.get("text", "") for n in root.iter("node")
                      if n.get("package") == "com.android.settings"]
            sizes = [s for s in values if re.search(r"[\d.]+\s*(?:MB|GB)\b", s)]
            if sizes:
                print("Android app storage", label, sizes)
                return
        print("Settings did not provide a per-app measurement", label)
    finally:
        d.shell("input", "keyevent", "4")
        time.sleep(2)


def pick_file():
    path = "/sdcard/qa-picker.xml"
    for attempt in range(14):
        time.sleep(1)
        if "dumped to" not in d.shell("uiautomator", "dump", path):
            continue
        raw = d.adb("exec-out", "cat", path)
        d.shell("rm", "-f", path)
        root = ET.fromstring(raw[raw.index("<?xml"):raw.index("</hierarchy>")+12])
        for n in root.iter("node"):
            if "documentsui" not in n.get("package",""):
                continue
            if n.get("text","").startswith("DayleafQA") or (attempt > 2 and n.get("text") == "Downloads"):
                x,y,r,b = map(int,re.findall(r"\d+", n.get("bounds")))
                d.shell("input", "tap", str((x+r)//2), str((y+b)//2))
                if n.get("text","").startswith("DayleafQA"):
                    return
                break
    raise RuntimeError("Model not found in the Android document picker")


def compose(question):
    # Flutter's empty EditText can have no accessibility hint. The intro
    # copy also starts with "Ask anything". Target the row between its icons.
    d.locate("Scan printed text", False)
    row = {text.strip(): list(map(int, re.findall(r"\d+", bounds)))
           for text, bounds in d.nodes() if text.strip() in {"Scan printed text", "Send"}}
    left, right = row["Scan printed text"], row["Send"]
    if left[2] >= right[0] or min(left[3], right[3]) <= max(left[1], right[1]):
        raise RuntimeError("Unexpected composer layout")
    x, y = (left[2] + right[0]) // 2, (left[1] + left[3]) // 2
    d.shell("input", "tap", str(x), str(y))
    time.sleep(1)
    d.shell("input", "text", question.replace(" ", "%s"))
    time.sleep(1)
    if "mInputShown=true" in d.shell("dumpsys","input_method"):
        d.shell("input","keyevent","4")
        time.sleep(1)


def submit(question):
    compose(question)
    d.locate("Send", exact=True)


def ask(question, name, plan=False):
    submit(question)
    start = time.monotonic()
    if plan:
        d.locate("Allow for this chat")
    time.sleep(2)
    texts = until(lambda lines: "Send" in lines and
                  any(s.startswith(("Retry", "Copy", "Review seven days")) for s in lines) and
                  not any(s.startswith("Stop") for s in lines))
    if any(s.startswith("Retry") or "Interrupted" in s for s in texts):
        raise RuntimeError("Unsuccessful conversation " + repr(texts)[:520])
    shot(name)
    print("Synthetic QA",round(time.monotonic()-start,1), repr(texts)[-900:], flush=True)


def restart():
    d.shell("am","force-stop",d.package)
    d.shell("am","start","-W","-n",d.component)
    d.locate("Today",False)


def exercise():
    d.run()
    print("System ABIs", d.shell("getprop","ro.product.cpu.abilist"))
    shot("01-care")
    measure_storage("before model")
    model = Path(os.environ["MODEL"])
    print("Guest storage before model",d.shell("df","-k","/data").splitlines()[-1])
    d.adb("push", str(model), "/sdcard/Download/DayleafQA.litertlm")
    d.shell("am","broadcast","-a","android.intent.action.MEDIA_SCANNER_SCAN_FILE","-d","file:///sdcard/Download/DayleafQA.litertlm")
    d.locate("Ask")
    d.locate("On-device AI")
    d.locate("Import model file",scroll=True)
    pick_file()
    until(lambda texts: any("Load and test Qwen3" in x for x in texts))
    print("Storage with both source and verified copy", d.shell("df","-k","/data").splitlines()[-1])
    d.shell("rm","-f","/sdcard/Download/DayleafQA.litertlm")
    print("Storage after installation",d.shell("df","-k","/data").splitlines()[-1])
    d.locate("Load and test Qwen3",scroll=True)
    until(lambda texts: any("Use Qwen3" in x for x in texts))
    print("Load details",visible()[:10])
    print("Storage after loading", d.shell("df","-k","/data").splitlines()[-1])
    shot("02-ready")
    d.locate("Use Qwen3")
    d.locate("Use this option")
    d.shell("cmd","connectivity","airplane-mode","enable")
    if d.shell("settings","get","global","airplane_mode_on").strip() != "1":
        raise RuntimeError("Offline mode not confirmed")
    restart()
    d.locate("Ask")
    d.locate("Qwen3 · On this phone",False)
    ask("Name one ocean next to Peru", "03-ocean")
    ask("What is its first letter", "04-follow-up")
    print("Completed offline conversation after restart",flush=True)
    measure_storage("after inference")
    d.locate("Qwen3 · On this phone")
    metrics = until(lambda lines: any("Last local answer" in s for s in lines), timeout=45)
    print("Runtime measurements", metrics[:12])
    shot("04-runtime")
    d.shell("input", "keyevent", "4")
    time.sleep(1)
    print([s.strip() for s in d.shell("dumpsys","meminfo",d.package).splitlines() if "TOTAL" in s][:4])
    d.shell("pm","grant",d.package,"android.permission.POST_NOTIFICATIONS")
    ask("Plan my skin routine for five minutes at 07:30 for seven days","05-draft",True)
    d.locate("Review seven days")
    d.locate("Your week",False)
    print("Draft diff", repr(visible())[:840])
    d.locate("5 min mornings", False)
    shot("06-preview")
    d.locate("Enable reminders",scroll=True)
    d.locate("Apply selected changes",scroll=True)
    time.sleep(3)
    def check_reminders():
        alarms = d.shell("dumpsys", "alarm")
        active = sorted(set(re.findall(r"\*walarm\*:(20\d\d:\d{1,2}:\d{1,2}:7:30)\b", alarms)))
        print("Android 07:30 reminders", active)
        if d.package not in alarms or not active:
            raise RuntimeError("Missing Android alarm for the selected time")
    check_reminders()
    restart()
    check_reminders()
    d.locate("Care")
    d.locate("Undo week changes",False,scroll=True)
    shot("07-reopened")
    d.locate("Undo week changes")
    d.locate("Continue")
    time.sleep(3)
    d.locate("Plan seven days", False, scroll=True)
    if any("Undo week changes" in s for s in visible()):
        raise RuntimeError("Undo failed")
    print("Verified plan review, approval, Android alarms, restart and undo")
    # The engine has been released by a process restart, so this exercises
    # cancellation while the real model is loading, even on fast runners.
    d.locate("Ask")
    d.locate("New chat", exact=True)
    d.locate("Use my records · 0", False)
    submit("Write a story about a very old clock")
    d.locate("Stop", False, exact=True)
    started = time.monotonic()
    d.locate("Stop", exact=True)
    d.locate("Retry", False, exact=True)
    print("Cancellation to visible Retry including UI polling (s)", round(time.monotonic()-started, 2))
    d.locate("New chat", exact=True)
    d.locate("What’s on your mind?", False)
    shot("08-reset")
    if any("Retry" in s or "old clock" in s for s in visible()):
        raise RuntimeError("Interrupted answer appeared in a new conversation")


def main():
    if os.getenv("GITHUB_ACTIONS") != "true" or d.package not in {"app.dayleaf.dayleaf.preview","app.dayleaf.dayleaf.dev"}:
        raise RuntimeError("CI test packages only")
    try:
        exercise()
    except Exception:
        shot("failure")
        print("Last controls", repr(visible())[:900])
        for line in d.shell("logcat","-d","-t","400").splitlines():
            if any(x in line for x in ["Fatal signal", "OutOfMemory", "FATAL EXCEPTION","UnsatisfiedLinkError","NoSuchMethodError", "ClassNotFoundException"]):
                print(line[:250])
        raise


if __name__=="__main__":
    main()
