#!/usr/bin/env python3
"""Measures how often each combination of signals proved right and writes Sources/ShowKit/Resolve/TrustTable.swift.

    scripts/trust.py            refit: score the messy practice sets, add unseen.tsv, write the table
    scripts/trust.py --figures  the same without writing; each collector is judged by a table made from the others

Practice sets hide mistakes once the code has been mended against them, so half of the evidence is unseen.tsv: signals taken
before anyone had read the set. For a new set, FIRST run `showsort signals <set>.json >> scripts/unseen.tsv`, then read it.
"""
import collections, pathlib, re, subprocess, sys

# Strongest signal first: a combination too rare to judge takes after the shorter one it begins with.
ORDER = {"band": ["odd", "nights", "known", "guess"], "venue": ["odd", "town", "filled", "agree", "known"],
         "date": ["clash", "nights", "prior", "known", "alone"], "songs": ["odd", "prior", "alike", "count"]}
FLOOR = {"band": .75, "venue": .85, "date": .9, "songs": .8}
PULL = 3


def load(path):
    return read(open(path, encoding="utf-8"))


def read(lines):
    rows = []
    for line in lines:
        corpus, case, n, topic, right, wanted, now, sig = line.rstrip("\n").split("\t")
        rows.append(dict(corpus=corpus, show=(corpus, case, n), topic=topic, right=right == "right", said=right, wanted=wanted == "wanted", now=now,
                         sig=dict(x.split("=", 1) for x in sig.split())))
    return rows


def paths(topic, sig):
    key = [f"{a}={sig.get(a)}" for a in ORDER[topic]]
    return [topic + "".join(" " + k for k in key[:i]) for i in range(len(key) + 1)]


def fit(rows):
    seen = collections.defaultdict(lambda: [0, 0])
    for r in rows:
        if r["topic"] in ORDER and r["sig"]:
            for p in paths(r["topic"], r["sig"]):
                seen[p][0] += r["right"]; seen[p][1] += 1
    rate = {}
    for p in sorted(seen, key=len):
        up = rate.get(p.rsplit(" ", 1)[0], .9) if " " in p else .9
        rate[p] = (seen[p][0] + PULL * up) / (seen[p][1] + PULL)
    return rate, seen


def stated(r, rate):
    sig, t = r["sig"], r["topic"]
    if sig.get("stray") == "y": return False  # Strangers.swift
    if t == "band":  # a rule, see Trust.hasEarnedBand; signals taken before it lack three of its own
        if "reads" not in sig: return r["now"] in ("ok", "bad")
        return not held(t, sig) and (sig["known"] == "y" or sig["odd"] == "n" and (sig["reads"] != "n" or (sig["agree"] == "2" or sig["slot"] == "y" or sig.get("listed") == "y" or sig.get("listed") == "p" and sig["guess"] == "n") and sig["opens"] != "x"))
    if not sig or t == "songs" and sig["whole"] == "n" or held(t, sig): return False
    if t == "venue" and sig.get("listed") == "y" and sig["odd"] == "n": return True  # Trust.hasEarnedRoom
    return next((rate[p] for p in reversed(paths(t, sig)) if p in rate), .9) >= FLOOR[t]


def held(t, sig):
    """Two answers stand against each other; no table settles that. Keep in step with Trust.isHeld."""
    if t == "songs": return sig["prior"].startswith("0") or sig["prior"].endswith("q")
    return sig["prior"] == "0" and (sig["against"] == "1" or t in ("date", "band"))


def outcome(facts, says):
    bad = ask = False
    for r in facts:
        t = r["topic"]
        if t == "lost": return {"right": "right", "rightlyUnknown": "right", "askedForHelp": "asked"}.get(r["said"], "wrong")
        if t in ORDER:
            s = says(r); bad |= s and not r["right"]; ask |= not s and r["wanted"]
        elif t == "order":
            unsure = r["sig"].get("prior") == "0"; bad |= not r["right"] and not unsure; ask |= unsure and r["wanted"]
        else: bad |= r["now"] == "bad"; ask |= r["now"] == "open"
    return "wrong" if bad else "asked" if ask else "right"


def tally(rows, says):
    shows = collections.OrderedDict()
    for r in rows: shows.setdefault(r["show"], []).append(r)
    return collections.Counter(outcome(f, says) for f in shows.values())


def line(name, c):
    n = sum(c.values()) or 1
    print(f"{name:16} {n:4} shows  right {100*c['right']/n:5.1f}  asked {100*c['asked']/n:5.1f}  wrong {100*c['wrong']/n:5.1f}")


def main():
    here = pathlib.Path(__file__).resolve().parent.parent
    sets = sorted(str(p) for p in (here / "Tests/ShowKitTests/Corpus").glob("*.json") if p.name[:4] in ("dev-", "mess"))
    now = read(subprocess.run([here / ".build/debug/showsort", "signals", *sets], capture_output=True, text=True, check=True).stdout.splitlines())
    unseen = load(here / "scripts/unseen.tsv")
    # The messy sets are nearly all awful, real shelves half tidy: the tidy ones count twice.
    tidy = [r for r in now if r["corpus"].startswith("dev")]
    rows = unseen + now + tidy
    who = lambda r: re.sub(r"-?\d+$", "", r["show"][-2])
    total = collections.Counter()
    for w in sorted({who(r) for r in unseen}):
        rate, _ = fit([r for r in rows if who(r) != w])
        total += tally([r for r in unseen if who(r) == w], lambda r: stated(r, rate))
    line("unseen, left out", total)
    rate, seen = fit(rows)
    line("practice sets", tally(now, lambda r: stated(r, rate)))
    if "--figures" in sys.argv:
        for p in sorted(rate): print(f"{100*rate[p]:5.1f}%  {seen[p][0]:4} of {seen[p][1]:4}  {p}")
        return
    body = "\n".join(f'        "{p}": {round(100*rate[p])},  // {seen[p][0]} of {seen[p][1]}' for p in sorted(rate))
    floors = ", ".join(f".{t}: {round(100*f)}" for t, f in FLOOR.items())
    order = ", ".join(f'.{t}: [' + ", ".join(f'"{a}"' for a in o) + "]" for t, o in ORDER.items())
    (here / "Sources/ShowKit/Resolve/TrustTable.swift").write_text(f"/// Written by scripts/trust.py; don't edit. Percent right, by signals.\nextension Trust {{\n    static let order: [Question.Topic: [String]] = [{order}]\n    static let floors: [Question.Topic: Int] = [{floors}]\n    static let rates: [String: Int] = [\n{body}\n    ]\n}}\n")


main()
