"""Exact-APK QA. Only test synthetic prompts in a dedicated CI virtual device."""
import os
from pathlib import Path
import re
import time
import xml.etree.ElementTree as ET
import device as d


def visible():
    return [s for s, _ in d.nodes() if s]


def until(predicate, timeout=240):
    end = time.monotonic()+timeout
    while time.monotonic() < end:
        texts = visible()
        if predicate(texts):
            return texts
        if any(" · failed" in s or "could not finish" in s or "Interrupted" in s for s in texts):
            raise RuntimeError("Local inference or installation failed: " + repr(texts)[:470])
        time.sleep(1)
    raise RuntimeError("Timed out. Last QA screen " + repr(visible())[:480])


def pick_file():
    path = "/sdcard/qa-picker.xml"
    for attempt in range(14):
        time.sleep(1)
        if "dumped to" not in d.shell("uiautomator", "dump", path):
            continue
        raw = d.adb("exec-out", "cat", path)
        d.shell("rm", "-f", path)
        root = ET.fromstring(raw)
        for n in root.iter("node"):
            if "documentsui" not in n.get("package",""):
                continue
            if n.get("text","").startswith("DayleafQA") or (attempt > 3 and n.get("text") == "Downloads"):
                x,y,r,b = map(int,re.findall(r"\d+", n.get("bounds")))
                d.shell("input", "tap", str((x+r)//2), str((y+b)//2))
                if n.get("text","").startswith("DayleafQA"):
                    return
                break
    raise RuntimeError("Model not found in the Android document picker")


def ask(question):
    d.locate("Ask anything")
    d.shell("input","text",question.replace(" ","%s"))
    time.sleep(1)
    if "mInputShown=true" in d.shell("dumpsys","input_method"):
        d.shell("input","keyevent","4")
    d.locate("Send")
    time.sleep(2)
    texts = until(lambda lines: any(s.startswith("Retry") or s.startswith("Copy") for s in lines) and
                  not any(s.startswith("Stop") for s in lines))
    if any(s.startswith("Retry") for s in texts):
        raise RuntimeError("Unsuccessful conversation " + repr(texts)[:520])
    print("Synthetic QA", repr(texts)[-690:], flush=True)


def main():
    if os.getenv("GITHUB_ACTIONS") != "true" or d.package != "app.dayleaf.dayleaf.preview":
        raise RuntimeError("CI preview only")
    d.run()
    model = Path(os.environ["MODEL"])
    print("Guest bytes before model",d.shell("df","-k","/data").splitlines()[-1])
    d.adb("push", str(model), "/sdcard/Download/DayleafQA.litertlm")
    d.locate("Ask")
    d.locate("AI connections")
    d.locate("Import model file",scroll=True)
    pick_file()
    until(lambda texts: any("Load and test Qwen3" in x for x in texts))
    d.locate("Load and test Qwen3",scroll=True)
    until(lambda texts: any("Use Qwen3" in x for x in texts))
    print("Load details",visible()[:10])
    d.locate("Use Qwen3")
    d.locate("Use this option")
    d.shell("am","force-stop",d.package)
    d.shell("am","start","-W","-n",d.component)
    d.locate("Today",False)
    d.locate("Ask")
    d.locate("Qwen3 · On this phone",False)
    ask("Name one ocean next to Peru")
    ask("What is its first letter")
    print("Completed offline conversation after restart",flush=True)


if __name__=="__main__":
    main()
