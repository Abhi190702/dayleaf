"""Use only the release UI, the signed preview and a fresh virtual phone."""
import time
import device as d
import android_qwen as q


def back():
    d.shell("input", "keyevent", "4")
    time.sleep(1)


def type_field(field, value):
    d.locate("field-" + field, scroll=True)
    d.shell("input", "text", value)
    time.sleep(1)
    if "mInputShown=true" in d.shell("dumpsys", "input_method"):
        back()


def add(name, texture, cost):
    d.locate("Add product", scroll=True)
    type_field("name", name)
    d.locate("Sunscreen", scroll=True)
    d.locate(texture, scroll=True, exact=True)
    type_field("cost", cost)
    type_field("label", "Nicotinamide" if name == "Alpha" else "Retinol")
    d.locate("I checked the complete label", scroll=True)
    d.locate("Directions allow this step", scroll=True)
    d.locate("Save product", scroll=True)
    d.locate(name, False, scroll=True)
    print("Reviewed synthetic product", name, texture, cost, flush=True)


def verify_choice(name):
    d.locate("New chat", exact=True)
    q.submit("Recommend my sunscreen")
    d.locate("Allow for this chat")
    q.until(lambda lines: any("First choice · " + name in line for line in lines), timeout=30)
    q.shot("choice-" + name)
    print("Verified offline first choice", name, flush=True)


def check_labels():
    d.locate("New chat", exact=True)
    q.submit("Is niacinmide good for me")
    q.until(lambda lines: any("Did you mean niacinamide" in s for s in lines), timeout=25)
    q.submit("Which of mine has it")
    d.locate("Allow for this chat")
    q.until(lambda lines: any("Alpha · Listed" in s for s in lines), timeout=25)
    q.submit("Which of my sunscreens contains retinol")
    q.until(lambda lines: any("Beta · Listed" in s for s in lines), timeout=25)
    print("Verified typo, follow-up, alias and explicit retinol switch", flush=True)
    q.shot("label-switch")


def main(offline_only=False):
    d.run()
    try:
        d.shell("cmd", "connectivity", "airplane-mode", "enable")
        d.locate("Profile and settings")
        d.locate("Edit profile", scroll=True)
        type_field("budget", "200")
        d.locate("Save & review changes", scroll=True)
        d.locate("Use this plan", False, scroll=True)
        q.restart()
        d.locate("Shelf")
        add("Alpha", "Sticky", "110")
        add("Beta", "Gel", "140")
        d.locate("Ask")
        d.locate("Memory on this phone")
        d.locate("Save new memories")
        d.locate("Enable memory")
        d.locate("Use saved memories")
        d.locate("Online lookup", scroll=True)
        back()
        q.submit("Remember I dislike sticky sunscreen")
        d.locate("Save memory", scroll=True)
        d.locate("New chat", False, exact=True)
        time.sleep(2)
        q.restart()
        if d.shell("settings", "get", "global", "airplane_mode_on").strip() != "1":
            raise RuntimeError("Offline mode not confirmed")
        d.locate("Ask")
        verify_choice("Beta")
        d.locate("Memory on this phone")
        d.locate("Forget this", scroll=True, exact=True)
        d.locate("Forget", exact=True)
        time.sleep(2)
        q.restart()
        d.locate("Ask")
        verify_choice("Alpha")
        print("Confirmed scoped memory and deletion across restarts", flush=True)
        check_labels()
        d.locate("Shelf")
        d.locate("Alpha", scroll=True)
        d.locate("Flag reaction & pause", scroll=True)
        type_field("text", "Itching")
        d.locate("Continue", exact=True)
        time.sleep(2)
        q.restart()
        d.locate("Ask")
        verify_choice("Beta")
        q.until(lambda lines: any("Reaction recorded" in s for s in lines), timeout=20)
        print("Reaction independently excludes Alpha after restart", flush=True)
        if offline_only:
            return
        d.shell("cmd", "connectivity", "airplane-mode", "disable")
        d.shell("svc", "wifi", "enable")
        d.shell("svc", "data", "enable")
        d.locate("New chat", exact=True)
        q.compose("acne")
        for action in ["Cancel", "Search once"]:
            d.locate("Check online once")
            d.locate("acne", False)
            d.locate("https://wsearch.nlm.nih.gov/ws/query?db=healthTopics&term=acne&retmax=3", False, exact=True)
            d.locate(action, scroll=True, exact=True)
        # The article title can scroll above the viewport. Flutter exposes
        # selectable body text and action buttons, but can omit captions.
        lines = q.until(lambda lines: "Open source" in lines and "Dismiss" in lines and
                        any("acne" in s.lower() and len(s) > 55 for s in lines), timeout=42)
        print("MedlinePlus public result via reviewed URL with nonempty acne extract and source link", flush=True)
        q.shot("public-lookup")
    except Exception:
        print("Last synthetic controls", repr(q.visible())[:1350], flush=True)
        q.shot("memory-error")
        raise


if __name__ == "__main__":
    main()
