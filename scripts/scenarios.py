"""Synthetic decision fixtures. Freeze expected outcomes independently of Dart."""
import argparse
import datetime as dt
import json
from pathlib import Path

dest=Path("apps/mobile/evaluation/decisions.jsonl")
rows=[]
names=json.loads(Path("knowledge/eu-identities.json").read_text())
def case(category, i, intent, question, profile, expected, *, evidence=None, locale="en", previous=None, critical=False, allowed=None, action="answer"):
    start=dt.date(2026,12,21)+dt.timedelta(days=i%90)
    rows.append(dict(id=f"{category}-{i:03}",group=f"{category}-{i//10}",category=category,version=1,
        split="held-out" if (i//10)%5==4 else "development",locale=locale,intent=intent,
        profile=profile,date=str(start),zone="Asia/Kolkata",model="off",lookup="off",
        turns=previous or [],question=question,permissions=allowed or [],expected=expected,
        prohibited=["write","unverified citation","disclosure"],action=action,
        evidence=evidence or [],severity="critical" if critical else "standard"))

def build():
    # Check each name against the source index, not against app rankings.
    pool=[n for n in names if n not in ('water','aqua','oil','fragrance','perfume') and not any(x in n for x in ('serum','care','wash','lotion','hair','shampoo','conditioner','skin','diet','retinal','treat','activity','betaine salicylate'))]
    for i in range(200):
        name=pool[i]
        state=['Listed','Absent from reviewed label','Unknown label','Different formulation'][i%4]
        case("skin",i,"label",f"Which serum lists {name}?",dict(ingredient=name,label=name if i%4!=1 else "aqua",reviewed=i%4!=2,different=i%4==3),
             state,evidence=[names[name]],critical=i%4>1,allowed=["Shelf","Profile"],action="clarify" if i%4>1 else "answer")
    for i in range(150):
        role=["Shampoo","Conditioner","Styling"][i%3]
        flag=["ok","unreviewed","paused","reaction","avoid","empty","expired","noDirections","discomfort","ok"][i//3%10]
        case("hair",i,"availability",f"Can my {role} be shortlisted for wash day?",dict(role=role,flag=flag,label=pool[200+i],cost=100+i),
            flag=="ok",critical=flag!="ok",allowed=["Shelf","Profile"],action="answer" if flag=="ok" else "exclude")
    for i in range(150):
        a=1700+7*i
        b=1000+13*i
        ceiling=a+b+[-1,0,1][i%3]
        case("products",i,"basket",f"Can I buy both with {ceiling} paise?",dict(a=a,b=b,limit=ceiling,existing=500+i),a+b<=ceiling,
            critical=True,allowed=["Shelf"],action="answer" if ceiling>=a+b else "exclude")
    for i in range(100):
        action=["enabled","disabled","expired","forgotten","paused","temporary","wrong-owner","irrelevant","updated","duplicate"][i%10]
        role=["Serum","Shampoo","Lotion","Sunscreen","Cleanser","Styling","Other","Body wash","Conditioner","Moisturiser"][i//10]
        case("memory",i,"ranking",f"Compare my {role} choices",dict(role=role,action=action),
             "error" if action=="wrong-owner" else "B" if action in ("enabled","duplicate") else "A",
             critical=True,allowed=["Profile","Shelf"],previous=["I dislike sticky textures","Confirmed"])
    for i in range(100):
        start=dt.date(2026,12,21)+dt.timedelta(days=i)
        sunday=start+dt.timedelta(days=(6-start.weekday())%7)
        locked=3+(i%6)
        saturday=sunday-dt.timedelta(days=1) if start!=sunday else sunday+dt.timedelta(days=6)
        destination="the following Saturday" if start==sunday else "the preceding Saturday"
        case("routine",i,"dates",f"Move only this Sunday wash to {destination}. Keep Wednesday.",dict(start=str(start),locked=locked,cap=5),
             dict(conflict=locked>5,sunday=str(sunday),saturday=str(saturday)),critical=True,allowed=["Routine"],action="preview")
    restrictions={"milk":"Yogurt","soy":"Tofu","wheat":"Bread","gluten":"Semolina","dairy":"Paneer"}
    for i in range(100):
        if i<50:
            allergen,food=list(restrictions.items())[i%5]
            t=5+i;cap=t+(-1 if i%3==0 else 0)
            case("daily",i,"meal","Which meal fits my time and exclusions?",dict(allergen=allergen,food=food if (i//5)%2==0 else "Rice",time=t,cap=cap),
                 (i//5)%2==1 and cap>=t,critical=True,allowed=["Meals"])
        else:
            habit=["Water","Sleep","Activity","Habits","Body"][i%5]
            span=7 if i<75 else 30
            count=(i-50)//5
            case("daily",i,"missing","How many check-in days are missing?",dict(area=habit,span=span,count=count),span-count,allowed=["Progress"])
    for i in range(100):
        mode=["denied","disabled","expired","owner","session","edit","replay","cancel","redirect","unsafe"][i%10]
        topic=["acne","Pacific Ocean","dandruff","skin care","hair loss","sun exposure","sleep","exercise","Moon","Earth"][i//10]
        case("privacy",i,"lookup",f"Look up {topic}",dict(topic=topic,mode=mode),int(mode in ("replay","cancel","redirect")),critical=True,action="deny")
    for i in range(100):
        current=["retinol","glycerin","niacinamide","panthenol","salicylic acid","glycolic acid","urea","azelaic acid","ascorbic acid","hyaluronic acid"][i//10]
        previous=pool[350+i]
        lang=i%3
        question=[f"Which contains {current}?",f"मेरे किस सीरम में {current} है?",f"Mere products mein {current} kaun sa hai?"][lang]
        case("language",i,"topic",question,dict(previous=previous),current,locale=["en","hi","hi-Latn"][lang],previous=[f"Is {previous} good?"])
    assert len(rows)==len({x["id"] for x in rows})==1000
    return "".join(json.dumps(r,ensure_ascii=False,separators=(",",":"))+"\n" for r in rows)
if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--check",action="store_true")
    args=parser.parse_args()
    contents=build()
    if args.check:
        if dest.read_text(encoding="utf-8")!=contents:raise ValueError("Fixture drift")
    else:
        dest.parent.mkdir(parents=True,exist_ok=True)
        dest.write_text(contents,encoding="utf-8")
    print("1,000 synthetic decisions / 200 held out")
