"""Teaches the day director what a good answer is.

The rules below say which answer is right for which moment. The script writes example moments in the words of the game
(see Diary.swift), lets Google's Decision Maker learn from them, and saves small files for the app: one for the whole text with John's
timeline, and one (-now) for the summary alone. The app asks both and counts them the same. What a customer does next and the small jobs
have their own short texts and one file each.

    python3 -m venv .venv && .venv/bin/pip install mediapipe==1.5.0
    .venv/bin/python teach.py                      # learn, and write ComicStore/Resources/*.head
    .venv/bin/python teach.py check day1.jsonl     # compare with days recorded in the app with -trace

The aim: never bored, never overwhelmed, always a little challenge. Change a sentence in Diary.swift, and change it here too.
"""
import collections, json, pathlib, random, re, sys
import mediapipe as mp

D = mp.tasks.decision
HOME = pathlib.Path(__file__).resolve().parent.parent / "ComicStore" / "Resources"
EXAMPLES = collections.defaultdict(lambda: 60, chore=150)          # for every answer

# ---------------------------------------------------------------- the rules
# The game counts what gets too little attention (Habits.swift) and says it in these words.
HARDLY = {"leave": "John hardly puts comics back.", "find": "John hardly looks for comics for customers.", "return": "John hardly checks returned comics."}
RARE = {"ask for advice": "office", "sit down to read": "student", "look at the figures": "collector", "look at the rare comics": "collector", "drink coffee": "parent", "look into the mirror": "parent", "play the games": "skater"}
PLACES = ["the superhero shelf", "the manga shelf", "the sci-fi shelf", "the horror shelf", "the reading corner", "the figure shelf", "the middle of the store", "the entrance"]

def read(t):
    has = lambda x: x in t
    return dict(
        people=0 if has("The store is empty.") else 1 if has("Only one customer") else 3 if has("It is quiet.") else 6 if has("It is lively.") else 9,
        work=0 if has("nothing to do and waits") else 1 if has("one thing to do") else 2 if has("busy but in control") else 3 if has("many things to do") else 4,
        line=0 if has("no line") else 1 if has("short and patient") else 2 if has("short but impatient") else 3 if has("long but patient") else 4,
        angry=2 if has("Most customers are angry") else 1 if re.search(r"customers? (is|are) angry", t) else 0,
        happy=has("Customers are happy"), lost=has("just left angry"), poor=has("Money comes in slowly"),
        trouble=has("leaks") or has("fell down") or has("lights are out"), rush=has("rush hour"),
        far=has("John has not been at"),                                    # a place John pays no attention to
        least=next((c for c, w in HARDLY.items() if has(w)), ""),           # what John does least
        shy=next((g for w, g in RARE.items() if has(f"Customers hardly {w}.")), ""),          # who would do what customers do least
        lying=has("on the floor"), search=has("Somebody cannot find"), back=has("Somebody wants to return"))

def tension(s):
    """0 bored, 1 easy, 2 just right, 3 hard, 4 too hard"""
    z = s["work"]
    if s["line"] == 3: z = max(z, 2)
    if s["people"] >= 6: z = max(z, 1)
    if s["line"] == 4 or s["lost"] or s["angry"]: z = max(z, 3)
    if s["angry"] == 2 or (s["line"] == 4 and s["lost"]): z = 4
    return z

def chore(s, z):
    """A small job when John has time. First what he does least. Otherwise many people leave comics on the floor, a few need help, and somebody can always come back with one.
    When everything is just right there is none, but a place where John has not been for a long time is worth one: it happens there."""
    if z > (2 if s["far"] and s["people"] >= 2 else 1) or s["trouble"] or s["rush"]: return "none"
    if s["least"] == "leave" and s["people"] >= 2 or s["least"] == "find" and s["people"] and not s["search"] or s["least"] == "return" and not s["back"]: return s["least"]
    if s["people"] >= 6: return "find" if s["lying"] else "leave"
    if s["people"] >= 2: return "return" if s["search"] else "find"
    return "none" if s["back"] else "return"

def right(t):
    """How many come, whether something happens, the rush hour, the small jobs, and who comes."""
    s = read(t); z = tension(s)
    return dict(
        pace=["crowd" if s["people"] <= 1 else "more", "more" if s["people"] < 9 else "steady", "steady", "few", "stop"][z],
        event="none" if z > 1 or s["trouble"] or s["rush"] else "good" if s["poor"] else "bad",
        chore=chore(s, z),
        rush=["start", "start" if s["people"] < 9 else "keep", "keep", "end" if s["line"] == 4 or s["lost"] else "keep", "end"][z],
        guest="collector" if z < 2 and s["poor"] else s["shy"] if z < 3 and s["shy"] else ["skater", "office", "parent" if s["happy"] else "office", "student", "student"][z])

def fate(t):
    """What a customer does next."""
    has = lambda x: x in t
    if has("furious") or has("angry"): return "angry"
    if has("feel unhappy") or has("feel impatient") or has("was empty") or has("wrong comic"): return "leave"
    if has("brought them") or has("perfect answer") or has("found a comic") or has("feel happy"): return "buy"
    if has("often needs advice") or has("just came in") or has("hardly ask for advice"): return "ask"
    return "leave" if has("reads for a long time") or has("quick and impatient") else "buy"

# ---------------------------------------------------------------- example moments, in the words of the game
N = "No One Two Three Four Five Six Seven Eight Nine Ten Eleven Twelve".split()
WHO = ["a student", "a collector", "a skater", "an office worker", "a parent"]
TRAIT = ["reads for a long time", "buys several comics", "quick and impatient", "often needs advice", "comes with a child"]
DID = ["stood at the checkout", "served a customer at the checkout", "filled the shelf at superheroes", "filled the shelf at manga", "swept the floor in the store", "answered a question in the store",
       "waited with nothing to do at the checkout", "waited with nothing to do in the store", "fetched a box in the back room", "talked to a difficult customer in the store", "packed a parcel at the packing table",
       "put a comic back on the shelf", "found a comic for a customer at the shelf", "checked a returned comic in the store"]

def moment(r):
    n, work = r.randint(0, 11), r.choice([0, 0, 1, 1, 2, 3, 4])
    if n < 2: work = min(work, 1)
    q = 0 if n < 2 else r.choice([0, 0, 1, 2, 3, 4]); bad = q > 0 and r.random() < 0.1 + 0.18 * work
    a = min(n, r.choice([1, 1, 2, 3, n // 2 + 1])) if n and (bad or r.random() < 0.08) else 0
    t = ["The store is empty." if n == 0 else "Only one customer is in the store." if n == 1 else f"{N[n]} customers are in the store. " + ("It is quiet." if n < 4 else "It is lively." if n < 8 else "It is packed.")]
    t.append(["John has nothing to do and waits.", "John has one thing to do and keeps up easily.", "John is busy but in control.", "John has many things to do and struggles.", "John is overwhelmed and cannot keep up."][work])
    t.append("There is no line." if q == 0 else f"The line is {'short' if q < 3 else 'long'} " + (("but impatient." if q < 3 else "and angry.") if bad else ("and patient." if q < 3 else "but patient.")))
    if n: t.append(("Customers are happy." if r.random() < 0.6 else "Everybody is calm.") if a == 0 else "Most customers are angry." if a * 2 >= n else "One customer is angry." if a == 1 else f"{N[a]} customers are angry.")
    if work and r.random() < 0.35: t.append(r.choice(["One question is unanswered.", "Two questions are unanswered."]))
    if work and n and r.random() < 0.2: t.append("Somebody cannot find a comic.")
    if work and n and r.random() < 0.2: t.append("Somebody wants to return a comic.")
    if work and r.random() < 0.3: t.append(r.choice(["One comic lies on the floor.", "Two comics lie on the floor.", "Three comics lie on the floor."]))
    if a and r.random() < 0.35: t.append(r.choice(["Somebody just left angry.", "Two people just left angry."]))
    elif not a and r.random() < 0.4: t.append(f"{N[r.randint(4, 12)]} happy customers in a row.")
    if r.random() < 0.07: t.append(r.choice(["Water leaks from the ceiling.", "A shelf fell down.", "The lights are out."]))
    if work and r.random() < 0.3: t.append(r.choice(["One shelf is almost empty.", "Two shelves are almost empty.", "The floor is dirty."]))
    if n > 4 and r.random() < 0.12: t.append("It is rush hour.")
    if r.random() < 0.85:
        m, x = r.choice(["slowly", "at a normal speed", "quickly"]), r.choice(["slowly", "at a normal speed", "quickly"])
        t.append(f"Money comes in {m}: ${r.randint(0, 60) if m == 'slowly' else r.randint(60, 700)} a minute, ${r.randint(0, 1500)} today.")
        t.append(f"XP grows {x}: {r.randint(0, 90)} a minute, {r.randint(0, 300)} today.")
    short = " ".join(t); clock = 9 * 60 + r.randint(20, 400); at = lambda k: f"{(clock + k) // 60:02d}:{(clock + k) % 60:02d}"
    if n:
        mood = lambda: r.choice(["angry", "impatient", "unhappy", "angry because the line is slow"]) if a and r.random() < 0.5 else r.choice(["fine", "happy", "happy"])
        t.append("In the store now: " + "; ".join(f"{r.choice(WHO)} {r.choice(['looks at the shelf', 'reads a comic', 'waits in line', 'looks around', 'leaves with a bag', 'cannot find a comic', 'wants to return a comic'])}, {mood()}" for _ in range(min(n, 6))) + ".")
    came = [r.randrange(5) for _ in range(3)]
    t.append("Came in lately: " + "; ".join(f"{at(i * 9)} {WHO[c]}, {TRAIT[c]}" for i, c in enumerate(came)) + ".")
    t.append("John today: " + "; ".join(f"{at(i * 7)} {r.choice(DID)}" for i in range(6)) + ".")
    return short, " ".join(t)

REST = ["happy customers in a row", "Money comes in", "XP grows", "almost empty", "floor is dirty", "Everybody is calm", "Customers are happy"]
def brief(t):
    """Only what matters for the small jobs, like moment(brief:) in Diary.swift. In the whole text it drowns."""
    return " ".join(x for x in re.split(r"(?<=[.]) (?=[A-Z])", t) if not any(w in x for w in REST))

def habits(r):
    """What there was too little of: John's part for the small jobs, the customers' part for who comes in."""
    john = [f"John has not been at {r.choice(PLACES)} for a long time."] * (r.random() < 0.6) + [r.choice(list(HARDLY.values()))] * (r.random() < 0.6)
    return " ".join(john), f" Customers hardly {r.choice(list(RARE))}." if r.random() < 0.4 else ""

def person(r):
    k, new = r.randrange(5), r.random() < 0.35
    line, asks = not new and r.random() < 0.25, not new and r.random() < 0.12
    doing = "waits in line" if line else "waits for advice" if asks else r.choice(["looks at the shelf", "looks around", "reads a comic"])
    feels = r.choice(["angry because the line is slow", "impatient", "happy"]) if line else r.choice(["angry because nobody answers", "has a question"]) if asks else r.choice(["fine", "happy", "fine"]) if new else r.choice(["angry", "unhappy", "fine", "fine", "happy"])
    t = [f"{WHO[k][0].upper()}{WHO[k][1:]} {doing}. They feel {feels}.", f"They are somebody who {['reads for a long time', 'buys several comics', 'is quick and impatient', 'often needs advice', 'comes with a child'][k]}."]
    if not new:
        missed = r.random() < 0.18
        if missed: t.append("The shelf they wanted was empty.")
        if r.random() < 0.25: t.append(r.choice(["John gave them a perfect answer.", "John's answer was half right.", "John gave them the wrong comic.", "John brought them the comic they wanted."]))
        if not missed and (line or r.random() < 0.3): t.append("They found a comic they like.")
        if line: t.append(f"They wait in line for {r.randint(1, 30)} seconds.")
    if r.random() < 0.1: t.append("The floor is dirty.")
    t.append("They just came in." if new else f"They are here for {r.randint(9, 80)} seconds.")
    return " ".join(t)

def lessons():
    r, h = random.Random(5), random.Random(7); out = collections.defaultdict(lambda: collections.defaultdict(list)); rarely = []
    for _ in range(9000):
        short, long = moment(r); john, rare = habits(h)
        for q, (now, all_) in dict(pace=(short, long), event=(short, long), rush=(short, long), guest=(short + rare, long + rare), chore=(brief(short + " " + john),) * 2).items():
            a = right(short + rare if q == "guest" else short + " " + john)[q]
            if len(out[q][a]) >= EXAMPLES[q]: continue
            out[q][a].append(all_)
            if q != "chore": out[q + "-now"][a].append(now)
        p = person(r); a = fate(p)
        if len(out["fate"][a]) < EXAMPLES["fate"]: out["fate"][a].append(p)
        p = person(h) + " Customers hardly ask for advice."          # only somebody who has nothing yet hears that
        if fate(p) == "ask" and len(rarely) < 15: rarely.append(p)
    out["fate"]["ask"] += rarely
    return out

# ---------------------------------------------------------------- learning and checking
def maker():
    return D.DecisionMaker.create_from_options(D.DecisionMakerOptions(base_options=mp.tasks.BaseOptions(model_asset_path=str(HOME.parent.parent / "Model" / "embeddinggemma-2-text-270m.litertlm")), max_num_tokens=2048))

CLOSE = dict(pace=["crowd", "more", "steady", "few", "stop"])   # one step off is no mistake here

def check(m, files):
    days = [json.loads(x) for f in files for x in open(f)]; days = [x for x in days if "short" in x]
    people = [p["text"] for x in days for p in x["people"]]; random.Random(1).shuffle(people); people = people[:250]
    def words(x, q, k): return brief(x["short"] + " " + x["john hardly"]) if q == "chore" else x[k] + (x["customers hardly"] if q == "guest" else "")
    todo = {q: ([words(x, q, "text") for x in days], [right(x["short"] + " " + (x["customers hardly"] if q == "guest" else x["john hardly"]))[q] for x in days]) for q in ("pace", "event", "rush", "chore", "guest")} | {"fate": (people, [fate(p) for p in people])}
    def odds(name, texts): return [x["q"].probabilities for x in m.evaluate_batch(contexts=texts, questions={"q": D.ChoiceQuestion(fitted_head=(HOME / f"director-{name}.head").read_bytes())})]
    for q, (texts, want) in todo.items():
        all_ = odds(q, texts); now = all_ if q in ("fate", "chore") else odds(q + "-now", [words(x, q, "short") for x in days])
        got = [max(a, key=lambda k: (a[k] + 1e-6) * (b[k] + 1e-6)) for a, b in zip(all_, now)]
        each = collections.defaultdict(list)
        for g, w in zip(got, want): each[w].append(g == w)
        o = CLOSE.get(q); near = f", or one step off {sum(abs(o.index(g) - o.index(w)) < 2 for g, w in zip(got, want)) / len(want):.0%}" if o else ""
        print(f"{q}: {len(want)} real moments, right {sum(g == w for g, w in zip(got, want)) / len(want):.0%}{near};", ", ".join(f"{k} {sum(v)}/{len(v)}" for k, v in sorted(each.items())), "; said", dict(collections.Counter(got)), flush=True)

if __name__ == "__main__":
    with maker() as m:
        if len(sys.argv) > 2 and sys.argv[1] == "check": check(m, sys.argv[2:])
        else:
            only = sys.argv[1:]
            for q, answers in lessons().items():
                if only and q.split("-")[0] not in only: continue
                f = HOME / f"director-{q}.head"; f.write_bytes(m.export_fitted_head(D.ChoiceQuestion(examples=dict(answers))))
                print(f"{f.name}: {f.stat().st_size} bytes,", {k: len(v) for k, v in answers.items()}, flush=True)
