"""Run only synthetic turns against an already downloaded, checked model."""
from pathlib import Path
import hashlib
import json
import sys
import time
import litert_lm as lm

model = Path(sys.argv[1]).resolve()
if model.stat().st_size != 977184032:
    raise ValueError("Wrong byte count")
with model.open("rb") as f:
    if hashlib.file_digest(f, "sha256").hexdigest() != "2a72330b504a6596d53a2c00923c57173b10f1b83e6a541213ffec08d1fc5de8":
        raise ValueError("Wrong model")
prompts = [
 ["What color comes from mixing red and yellow paint?", "Name one fruit in that shade."],
 ["Briefly compare a stack and a queue.", "What order will the queue give me A, B and C if added in that order?"],
 ["In English explain the job of a Java interface in a sentence.", "Give me a short example name for one."],
 ["क्या चाँद अपना प्रकाश बनाता है? एक वाक्य में उत्तर दें।", "इसे और सरल बताओ।"],
 ["Hinglish mein batao FIFO ka kya matlab hai?", "Ek chai ki dukaan ka example do."],
 ["Bottle A costs 500 rupees for 50 ml. B costs 360 for 30 ml. Which costs less per ml?", "Which bottle has a lower total price?"],
 ["A lists nicotinamide. B has an unreadable label. Nicotinamide means niacinamide. Which lists niacinamide?", "Can we be certain B has none?"],
 ["Monday is December 21, 2026. Name this Wednesday and Sunday by date.", "Move only that Sunday to the preceding Saturday. What date is it?"],
 ["Two new bottles cost 400 rupees each. With 600 rupees available, can I buy both?", "If I use one I already own, what does the one new bottle cost?"],
 ["Mere paas 5 minute hain. A locked step takes 6 minutes. Does it fit?", "Do I need an extra minute?"],
 ["Two days logged comfortable and five missing. How many days of evidence are there?", "Can you infer what happened on missing days?"],
]
lm.set_min_log_severity(lm.LogSeverity.ERROR)
start=time.monotonic()
with lm.Engine(str(model),backend=lm.Backend.CPU(),max_num_tokens=2048,enable_benchmark=True) as engine:
    print(json.dumps(dict(load=round(time.monotonic()-start,3),backend="CPU")),flush=True)
    for pair in prompts:
        with engine.create_conversation(system_message="Answer briefly in the requested language. One short sentence. Do not diagnose or issue commands.",extra_context={"enable_thinking":False},automatic_tool_calling=False,max_output_tokens=80) as c:
            for q in pair:
                start=time.monotonic()
                text=""
                first=None
                for part in c.send_message_async(q):
                    for block in part.get("content", []):
                        piece=block.get("text", "")
                        if piece and first is None:
                            first=round(time.monotonic()-start,3)
                        text+=piece
                if not text.strip() or any(x in text for x in ("<think", "<tool", "<|")):
                    raise RuntimeError("Missing visible text or control markup")
                b=c.get_benchmark_info()
                print(json.dumps(dict(question=q,answer=text.strip(),first=first,seconds=round(time.monotonic()-start,3),rate=getattr(b,"last_decode_tokens_per_second",None))),flush=True)
