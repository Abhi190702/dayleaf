"""Opt-in network QA on a disposable test AVD only, with no account or keys."""
import os
import time
import device as d
import android_qwen as q


def main():
    if os.getenv("GITHUB_ACTIONS") != "true" or d.package != "app.dayleaf.dayleaf.preview":
        raise RuntimeError("Test preview on hosted CI only")
    d.run()
    d.shell("svc", "wifi", "enable")
    d.locate("Ask")
    d.locate("AI connections")
    d.locate("Download Qwen3", scroll=True)
    d.locate("Download now")
    q.until(lambda lines: any("of 977.2 MB" in x for x in lines))
    d.locate("Pause")
    q.until(lambda lines: any("paused" in x for x in lines))
    print("Paused", q.visible()[:12])
    d.locate("Resume or retry", scroll=True)
    d.locate("Download now")
    q.until(lambda lines: any("Load and test Qwen3" in x for x in lines), timeout=650)
    print("Activated after digest verification", q.visible()[:12])
    d.shell("svc", "wifi", "disable")
    d.locate("Remove model", scroll=True)
    d.locate("Remove", exact=True)
    q.until(lambda lines: any("removed" in x for x in lines))
    d.shell("input", "keyevent", "4")
    time.sleep(1)
    q.restart()
    d.locate("Morning", scroll=True)
    d.locate("1 / 3", False)
    d.locate("Ask")
    d.locate("Offline guidance", False)
    print("Download, pause, retry, digest, removal and journal continuity passed.")


if __name__ == "__main__":
    try:
        main()
    except Exception:
        print("Last synthetic screen", repr(q.visible())[:640])
        raise
