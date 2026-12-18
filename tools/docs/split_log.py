"""Move DESIGN.md's Decision log entries more than a week old into docs/collection/decisions/<yyyy-mm>.md
(Pete, 18 Dec 2026, the review's T6: DESIGN.md had grown past 800 KB, too big to read whole).

usage: python tools/docs/split_log.py [yyyy-mm-dd]
Entries dated before the given day (default: a week ago) move as they are, word for word; each month's file keeps
its entries newest first, and entries already there stay. Run it from anywhere; it finds the repo from its own path.
"""
import datetime, os, re, sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
cutoff = sys.argv[1] if len(sys.argv) > 1 else (datetime.date.today() - datetime.timedelta(days=7)).isoformat()
ENTRY = re.compile(r"- (\d{4}-\d{2}-\d{2})")
NOTE = ("Entries more than a week old are moved, word for word, into [`docs/collection/decisions/`](docs/collection/decisions/), "
        "one file a month, newest first (`tools/docs/split_log.py`; CLAUDE.md rule 4).\n\n")
NAMES = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
         "November", "December"]


def entries(text: str) -> list:
    out, cur = [], None
    for ln in text.splitlines(keepends=True):
        m = ENTRY.match(ln)
        if m:
            cur = [m.group(1), [ln]]
            out.append(cur)
        elif cur is not None:
            cur[1].append(ln)
        elif ln.strip():
            raise SystemExit("text before the first entry: " + ln[:120])
    return out


dp = os.path.join(REPO, "DESIGN.md")
t = open(dp, encoding="utf-8").read()
key = "## Decision log\n"
a = t.index(key) + len(key)
b = t.index("\n## Parking lot", a) + 1
log = t[a:b]
if log.startswith(NOTE):
    log = log[len(NOTE):]
allx = entries(log)
keep = [e for e in allx if e[0] >= cutoff]
move = [e for e in allx if e[0] < cutoff]
months: dict = {}
for e in move:
    months.setdefault(e[0][:7], []).append(e)
ddir = os.path.join(REPO, "docs", "collection", "decisions")
os.makedirs(ddir, exist_ok=True)
for ym, es in sorted(months.items()):
    p = os.path.join(ddir, ym + ".md")
    head = ("# Decision log, %s %s\n\nMoved from DESIGN.md's Decision log once more than a week old, word for word. "
            "Newest first.\n\n" % (NAMES[int(ym[5:]) - 1], ym[:4]))
    old = []
    if os.path.exists(p):
        body = open(p, encoding="utf-8").read()
        old = entries(body[body.index("\n- ") + 1:])
    both = sorted(es + old, key=lambda e: e[0], reverse=True)   # stable: one day's entries keep their order
    open(p, "w", encoding="utf-8", newline="").write(head + "".join("".join(e[1]).rstrip("\n") + "\n" for e in both))
    print("%s: %d moved, %d there before" % (ym, len(es), len(old)))
t2 = t[:a] + NOTE + "".join("".join(e[1]) for e in keep).rstrip("\n") + "\n\n" + t[b:]
open(dp, "w", encoding="utf-8", newline="").write(t2)
print("kept %d (from %s), moved %d; DESIGN.md %d KB -> %d KB" % (len(keep), cutoff, len(move), len(t.encode()) // 1024,
                                                              len(t2.encode()) // 1024))
