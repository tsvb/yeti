#!/usr/bin/env python3
"""Measures how often each combination of signals proved right and writes Sources/ShowKit/Resolve/TrustTable.swift.

    swift build && .build/debug/showsort signals Tests/ShowKitTests/Corpus/{dev,messy}-*.json > signals.tsv
    scripts/trust.py signals.tsv            # figures only, each set judged by a table made from the others
    scripts/trust.py signals.tsv --write    # and the table, made from all of them
"""
import collections, pathlib, sys

# Strongest signal first: a combination too rare to judge takes after the shorter one it begins with.
ORDER = {"band": ["known", "odd", "guess"], "venue": ["town", "known", "odd", "prior"], "date": ["prior", "agree"], "songs": ["count", "odd"]}
FLOOR = {"band": .8, "venue": .7, "date": .8, "songs": .7}
PULL = 3


def load(path):
    rows = []
    for line in open(path, encoding="utf-8"):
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
    if not sig or t == "songs" and sig["whole"] == "n" or held(t, sig): return False
    return next((rate[p] for p in reversed(paths(t, sig)) if p in rate), .9) >= FLOOR[t]


def held(t, sig):
    """Two answers stand against each other; no table settles that. Keep in step with Trust.isHeld."""
    if t == "songs": return sig["prior"].startswith("0") or sig["prior"].endswith("q")
    return sig["prior"] == "0" and (sig["against"] == "1" or t == "date")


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
    rows, total, write = load(sys.argv[1]), collections.Counter(), "--write" in sys.argv
    for s in sorted({r["corpus"] for r in rows}):
        rate, _ = fit([r for r in rows if r["corpus"] != s])
        c = tally([r for r in rows if r["corpus"] == s], lambda r: stated(r, rate))
        line(s, c); total += c
    line("all, left out", total)
    line("as built", tally(rows, lambda r: r["now"] in ("ok", "bad")))
    rate, seen = fit(rows)
    if "--all" in sys.argv or not write:
        for p in sorted(rate): print(f"{100*rate[p]:5.1f}%  {seen[p][0]:4} of {seen[p][1]:4}  {p}")
    if write:
        out = pathlib.Path(__file__).parent.parent / "Sources/ShowKit/Resolve/TrustTable.swift"
        body = "\n".join(f'        "{p}": {round(100*rate[p])},  // {seen[p][0]} of {seen[p][1]}' for p in sorted(rate))
        floors = ", ".join(f".{t}: {round(100*f)}" for t, f in FLOOR.items())
        order = ", ".join(f'.{t}: [' + ", ".join(f'"{a}"' for a in o) + "]" for t, o in ORDER.items())
        out.write_text(f"/// Written by scripts/trust.py from every practice set; don't edit. Percent right, by signals.\nextension Trust {{\n    static let order: [Question.Topic: [String]] = [{order}]\n    static let floors: [Question.Topic: Int] = [{floors}]\n    static let rates: [String: Int] = [\n{body}\n    ]\n}}\n")


main()
