"""Made-up shows about one thing: which song is on which file. Writes Tests/ShowKitTests/Corpus/songs-1.json and songs-2.json."""
import hashlib, json, os
OUT = os.path.join(os.path.dirname(__file__), "../../../Tests/ShowKitTests/Corpus/songs-1.json")
BANDS = ["Marlow Pines", "Iron Lark", "The Tin Sparrows", "Velvet Quarry", "Harbor Lights", "Paper Foxes"]
ROOMS = [("Turner Hall", "Milwaukee", "WI"), ("Fox Theatre", "Boulder", "CO"), ("Orange Peel", "Asheville", "NC"), ("Bijou Theatre", "Knoxville", "TN"), ("Tipitina's", "New Orleans", "LA"), ("Higher Ground", "South Burlington", "VT")]
POOL = ["Copper Kettle", "Long Way Down", "Slow Boat", "Blue Dog", "Paper Lantern", "Gravel Road", "Winter Coat", "The Old Country", "Magpie", "Seven Bridges", "Lantern Jaw", "Half a Mile",
        "Dust on the Dial", "Kitchen Radio", "Bramble", "Northbound Train", "Little Harbor", "Cinder Hill", "Ask the River", "Tall Grass", "Broken Clock", "Moth and Flame", "Salt Water Taffy", "Weathervane"]
cases = []

def header(k):
    b, (v, c, r) = BANDS[k % 6], ROOMS[(k // 6 + k) % 6]
    d = (1979 + k % 40, 1 + k % 12, 13 + k % 15)
    return b, v, c, r, "%04d-%02d-%02d" % d

def songs(k, n): return [POOL[(k * 5 + i) % len(POOL)] for i in range(n)]

def case(name, files, text, want, k=None, files_for=None, notSongs=None, head=True, extra=None, starts=None, day=None, tail=""):
    """files: (name, title tag or None, seconds or None[, more tags]). text: a string or None."""
    k = len(cases) if k is None else k
    b, v, c, r, d = header(k)
    top = f"{d} {b} - {v}, {c}, {r}"
    out = []
    for i, f in enumerate(files):
        n, title, sec = f[:3]
        tags = {"other": {}, "hasPicture": False}
        if title is not None: tags["title"] = title
        if len(f) > 3: tags.update(f[3])
        sec = sec if sec else 180 + (i * 97 + k * 31) % 260
        h = hashlib.md5(f"{k}{name}{n}".encode()).hexdigest()
        out.append({"path": f"{top}/{n}", "size": 90000 * sec, "audio": {"codec": {"m4a": "aac"}.get(n.rsplit(".", 1)[1].lower(), n.rsplit(".", 1)[1].lower()), "sampleRate": 44100, "channels": 2, "bitDepth": 16, "frames": int(44100 * sec), "audioHash": h, "tags": tags}})
    if text is not None:
        body = (f"{b}\n{v}\n{c}, {r}\n{d}\n\n" if head else "") + text
        out.append({"path": f"{top}/info.txt", "size": len(body.encode()), "textString": body})
    for n, t in (extra or {}).items(): out.append({"path": f"{top}/{n}", "size": len(t.encode()), "textString": t})
    a = {"folders": [top], "band": b, "date": d, "venue": v, "city": c, "region": r, "songs": want}
    tied = files_for if files_for is not None else [f[0] for f in files] if len(want) == len(files) else None
    if tied: a["songFiles"] = [f"{top}/{n}" for n in tied]
    if notSongs: a["notSongs"] = notSongs
    if starts: a["starts"] = starts
    cases.append({"name": name, "files": out, "answer": {"shows": [a]}})

def blank(n, style="t%02d.flac", lengths=None): return [(style % (i + 1), None, lengths[i] if lengths else None) for i in range(n)]
def named(ts, style="%02d %s.flac", tags=False, lengths=None): return [(style % (i + 1, t.replace("/", "-").replace("?", "")), t if tags else None, lengths[i] if lengths else None) for i, t in enumerate(ts)]
def tagged(ts, style="t%02d.flac"): return [(style % (i + 1), t, None) for i, t in enumerate(ts)]
def lines(ts): return "\n".join(ts) + "\n"
def num(ts, style="%d. %s"): return lines([style % (i + 1, t) for i, t in enumerate(ts)])
def mmss(s): return "%d:%02d" % (s // 60, s % 60)

# 1. Plain lists in many dresses
S = songs(1, 8)
case("time-before-number", blank(8), lines(["[%s] %02d. %s" % (mmss(200 + 13 * i), i + 1, t) for i, t in enumerate(S)]), S)
S = songs(2, 9)
case("time-paren-before-number", blank(9), lines(["(%s) %d - %s" % (mmss(221 + 17 * i), i + 1, t) for i, t in enumerate(S)]), S)
S = songs(3, 7)
case("time-bare-before-number", blank(7), lines(["%s  %d. %s" % (mmss(250 + 11 * i), i + 1, t) for i, t in enumerate(S)]), S)
S = songs(4, 8)
case("number-time-title", blank(8), lines(["%02d %s %s" % (i + 1, mmss(250 + 11 * i), t) for i, t in enumerate(S)]), S)
S = songs(5, 8)
case("number-time-dash-title", blank(8), lines(["%d. (%s) - %s" % (i + 1, mmss(250 + 11 * i), t) for i, t in enumerate(S)]), S)
S = songs(6, 8)
case("bbcode-list", blank(8), "[b]Setlist:[/b]\n" + lines(["[i]%02d.[/i] %s" % (i + 1, t) for i, t in enumerate(S)]), S)
S = songs(7, 7)
case("notes-file-starts-with-songs", blank(7), num([t.lower() for t in S], "%d %s") + "\nphone in top pocket so it's muffled whenever i lean forward. cried at the last one\n", S, head=False)
S = songs(8, 6)
case("notes-file-bare-lower", blank(6), lines([t.lower() for t in S]) + "\nstood by the desk, left hand side. good night\n", S, head=False)
S = songs(9, 8)
case("letter-numbers", [("a%02d.flac" % (i + 1), None, None) for i in range(8)], "SIDE A:\n" + lines(["a%d %s" % (i + 1, t) for i, t in enumerate(S)]) + "\nSIDE B: blank\n", S)
S = songs(10, 10)
case("letter-numbers-two-sides", [("a%02d.flac" % (i + 1), None, None) for i in range(5)] + [("b%02d.flac" % (i + 1), None, None) for i in range(5)],
     lines(["A%d. %s" % (i + 1, t) for i, t in enumerate(S[:5])]) + "\n" + lines(["B%d. %s" % (i + 1, t) for i, t in enumerate(S[5:])]), S)
S = songs(11, 8)
case("star-bullets", blank(8), lines(["* " + t for t in S]), S)
S = songs(12, 8)
case("hash-numbers", blank(8), num(S, "#%d %s"), S)
S = songs(13, 9)
case("semicolons", blank(9), "Set 1: " + "; ".join(S[:5]) + "\nSet 2: " + "; ".join(S[5:]) + "\n", S)
S = songs(14, 9)
case("numbers-on-a-line", blank(9), " ".join("%d) %s" % (i + 1, t) for i, t in enumerate(S)) + "\n", S)
S = songs(15, 10)
case("sets-restart-numbers", blank(10, "d1t%02d.flac"), "Set I\n" + num(S[:6]) + "\nSet II\n" + num(S[6:]), S)
S = songs(16, 11)
case("three-discs-restart", [("d%dt%02d.flac" % (d, t), None, None) for d, n in ((1, 4), (2, 4), (3, 3)) for t in range(1, n + 1)], "Disc 1\n" + num(S[:4]) + "\nDisc 2\n" + num(S[4:8]) + "\nDisc 3\n" + num(S[8:]), S)
S = songs(17, 8)
case("encore-lines", blank(8), lines(S[:6]) + "encore:\n" + lines(S[6:7]) + "encore 2:\n" + lines(S[7:]), S)
S = songs(18, 9)
case("encore-break-line", blank(9), lines(S[:7]) + "-- encore break --\n" + lines(S[7:]), S)
S = songs(19, 8)
case("title-tab-time", blank(8), lines(["%s\t%s" % (t, mmss(200 + 13 * i)) for i, t in enumerate(S)]), S)
S = songs(20, 8)
case("dotted-leaders", blank(8), lines(["%d. %s ........ %s" % (i + 1, t, mmss(200 + 13 * i)) for i, t in enumerate(S)]), S)
S = songs(21, 8)
case("prefix-on-each", blank(8), num(S, "Track %d: %s"), S)
S = songs(22, 7)
case("pista-each", blank(7), num(S, "Pista %d: %s"), S)
S = songs(23, 7)
case("titel-each", blank(7), num(S, "Titel %02d - %s"), S)

# 2. Unknown songs
S = songs(24, 7)
for mark in ("?", "???", "ID?", "Unknown", "unknown title", "(new song?)", "[untitled]", "ID", "????? (instrumental)"):
    L = list(S); L[3] = mark
    W = list(S); W[3] = None
    case("unknown-mark-" + "".join(c if c.isalnum() else "q" for c in mark), blank(7), num(L), W)
L = [t for t in S]; L[2] = "?"; L[5] = "?"
W = [None if t == "?" else t for t in L]
case("unknown-bare-lines", blank(7), lines(L), W)
case("unknown-times-in-front", blank(7), lines(["[%s] %02d. %s" % (mmss(200 + i), i + 1, t) for i, t in enumerate(L)]), W)
case("unknown-in-file-names", named([t if t != "?" else "Unknown" for t in L]), None, W)
case("unknown-in-tags", tagged([t if t != "?" else "Unknown" for t in L]), None, W)
case("text-doesnt-know-files-do", named(S), num(L), S)

# 3. What isn't the list
S = songs(31, 8)
case("lineage-file-only", named(S), None, S, extra={"lineage.txt": "TV audio > reel > DAT > soundcard > Wavelab > FLAC\n\nGood sound.\n"})
case("gear-list-only", named(S), None, S, extra={"notes.txt": "Gear: Schoeps mk4 > kc5 > cmc6 > Sound Devices 722\nTransfer: 722 > Firewire > Wavelab 5 > flac 16\n"})
case("lineup-with-commas", blank(8), num(S) + "\nLineup: Ann Reed (guitar), Bo Marsh (bass), Cy Dunn (drums), Di Falk (keys)\n", S)
case("lineup-lines", blank(8), "Ann Reed - guitar, vocals\nBo Marsh - bass\nCy Dunn - drums\nDi Falk - keys\n\n" + num(S), S)
case("prose-review-no-list", named(S), "What a night. The band came on late, the room was hot, and by the second song nobody cared.\nThey closed with a long one and came back for two more. Best of the tour, easily.\n", S)
case("prose-review-blank-files", blank(8), "What a night. The band came on late, the room was hot, and by the second song nobody cared.\nThey closed with a long one and came back for two more. Best of the tour, easily.\n", [None] * 8)
case("prose-names-some-songs", blank(8), f"Opened with {S[0]}, which was rough, then a fine {S[2]}. {S[5]} had a guest on fiddle.\n", [None] * 8)
case("tour-dates-in-text", named(S), "Tour dates\n3/1 Omaha\n3/2 Lincoln\n3/4 Denver\n3/5 Boulder\n3/7 Salt Lake City\n3/8 Boise\n3/9 Portland\n3/11 Seattle\n", S)
case("remark-below-list", blank(8), lines(S) + "\ntyped from the j card 2011\n", S)
case("remark-glued-below", blank(8), lines(S) + "typed from the j card 2011\n", S)
case("remark-numbers", blank(8), num(S) + "\ntrack 6 has a tick\ntrack 7 fades in\n", S)
case("total-time-line", blank(8), num(S) + "Total: 61:22\n", S)

# 4. Counts that differ
S = songs(40, 8)
case("one-not-here", blank(7), num(S[:7]) + "8. " + S[7] + "   (not here, disc died before I copied it)\n", S[:7])
case("one-missing-note", blank(7), num(S[:7]) + "8. " + S[7] + " [missing]\n", S[:7])
case("cut-from-tape-note", blank(7), lines(S[:3] + [S[3] + " (not on tape)"] + S[4:]), S[:3] + S[4:])
case("segue-pair-one-file", blank(7), lines(S[:6]) + S[6] + " > " + S[7] + "\n", S, files_for=["t01.flac", "t02.flac", "t03.flac", "t04.flac", "t05.flac", "t06.flac", "t07.flac", "t07.flac"])
case("segue-pair-numbered-one-file", blank(7), num(S[:4]) + "5. " + S[4] + " > " + S[5] + "\n6. " + S[6] + "\n7. " + S[7] + "\n", S, files_for=["t01.flac", "t02.flac", "t03.flac", "t04.flac", "t05.flac", "t05.flac", "t06.flac", "t07.flac"])
case("slash-pair-numbered-one-file", blank(7), num(S[:4]) + "5. " + S[4] + " / " + S[5] + "\n6. " + S[6] + "\n7. " + S[7] + "\n", S, files_for=["t01.flac", "t02.flac", "t03.flac", "t04.flac", "t05.flac", "t05.flac", "t06.flac", "t07.flac"])
case("segue-pair-two-files", blank(8), num(S[:4]) + "5. " + S[4] + " > " + S[5] + "\n6. " + S[6] + "\n7. " + S[7] + "\n", S)
case("sandwich-one-file", blank(6), lines(S[:5]) + f"{S[5]} > {S[6]} > {S[5]}\n", S[:7] + [S[5]], files_for=["t%02d.flac" % i for i in (1, 2, 3, 4, 5, 6, 6, 6)])
F = named([S[0], S[1], "Tuning", S[2], S[3], S[4], "Banter", S[5], S[6], S[7]])
case("talk-files-between", F, num(S), [S[0], S[1], "Tuning", S[2], S[3], S[4], "Banter", S[5], S[6], S[7]], notSongs=[2, 6])
F = [(n, None, x) for (n, _, _), x in zip(blank(9), [40, 300, 280, 260, 310, 330, 250, 400, 290])]
case("crowd-file-first", F, num(S), [None] + S)
case("one-file-too-many-tagged", tagged(S[:5] + ["Crowd"] + S[5:]), lines(S), S[:5] + ["Crowd"] + S[5:], notSongs=[5])
case("text-short-tags-full", tagged(S), lines(S[:5]), S)
case("text-skips-one-tags-full", tagged(S), num(S[:3] + S[4:]), S)
case("text-extra-song-tags-full", tagged(S[:4] + S[5:]), num(S), S[:4] + S[5:])
case("count-off-no-clue", blank(10), lines(S), [None] * 10)
case("count-off-no-clue-short", blank(5), lines(S), [None] * 5)
T = [240, 321, 187, 402, 288, 365, 219, 276]
case("times-place-the-gap", [("t%02d.flac" % (i + 1), None, s) for i, s in enumerate(T[:3] + [150] + T[3:])], lines(["%s (%s)" % (t, mmss(s)) for t, s in zip(S, T)]), S[:3] + [None] + S[3:])
case("times-place-missing-song", [("t%02d.flac" % (i + 1), None, s) for i, s in enumerate(T[:4] + T[5:])], lines(["%s %s" % (t, mmss(s)) for t, s in zip(S, T)]), S[:4] + S[5:])

# 5. Sources that repair one another
S = songs(50, 8)
def typo(t, i): return t[:i] + t[i + 1:]
case("text-typo-names-right", named(S), num([typo(S[0], 3), S[1], typo(S[2], 2)] + S[3:]), S)
case("tags-typo-text-right", tagged([typo(S[0], 3), S[1], typo(S[2], 2)] + S[3:]), num(S), S)
case("tags-cut-at-30", tagged([("The Ballad of the " + t + " and the Moon")[:30] for t in S]), num(["The Ballad of the " + t + " and the Moon" for t in S]), ["The Ballad of the " + t + " and the Moon" for t in S])
case("names-squashed", [("%02d%s.flac" % (i + 1, t.replace(" ", "").lower()), None, None) for i, t in enumerate(S)], num(S), S)
case("names-short-forms", [("%02d %s.flac" % (i + 1, t.split()[0].lower()), None, None) for i, t in enumerate(S)], num(S), S)
case("tags-track-nn", [("t%02d.flac" % (i + 1), "Track %02d" % (i + 1), None) for i in range(8)], lines(S), S)
case("tags-audiotrack", [("t%02d.flac" % (i + 1), "AudioTrack %02d" % (i + 1), None) for i in range(8)], lines(S), S)
case("tags-are-band-nn", [("t%02d.flac" % (i + 1), BANDS[len(cases) % 6].lower() + " %02d" % (i + 1), None) for i in range(8)], None, [None] * 8)
case("names-are-band-nn", [(BANDS[len(cases) % 6].lower() + " %02d.flac" % (i + 1), None, None) for i in range(8)], lines(S), S)
case("camel-names", [("HL%02d%s.flac" % (i + 1, t.title().replace(" ", "")), None, None) for i, t in enumerate(S)], None, S)
case("label-dash-names", [("mrlp-%02d-%s.flac" % (i + 1, t.replace(" ", "_")), None, None) for i, t in enumerate(S)], None, S)
case("label-dash-one-word", [("MRLP-%02d-%s.flac" % (i + 1, t), None, None) for i, t in enumerate(["Magpie", "Bramble", "Weathervane", "Slow_Boat", "Tinker"])], None, ["Magpie", "Bramble", "Weathervane", "Slow Boat", "Tinker"])
b = BANDS[len(cases) % 6]
case("band-in-title-tags", [("%02d.flac" % (i + 1), f"{b} - {t}", None) for i, t in enumerate(S)], None, S)
b = BANDS[len(cases) % 6]
case("band-in-names", [("%02d-%s-%s.mp3" % (i + 1, b.lower().replace(" ", "_"), t.replace(" ", "_")), None, None) for i, t in enumerate(S)], None, S)
case("title-one-letter", [("%02d - %s.flac" % (i + 1, t), "%02d - %s" % (i + 1, t), None) for i, t in enumerate(["Magpie", "I", "Bramble", "Slow Boat", "O", "Tall Grass"])], None, ["Magpie", "I", "Bramble", "Slow Boat", "O", "Tall Grass"])
case("tags-all-one-title", [("%02d %s.flac" % (i + 1, t), "Live 1999", None) for i, t in enumerate(S)], None, S)
case("tags-shifted-by-one", [("%02d %s.flac" % (i + 1, t), S[(i + 1) % 8], None) for i, t in enumerate(S)], num(S), S)
case("tags-other-show", [("%02d.flac" % (i + 1), t, None, {"album": "Some Other Night 2003-05-05", "date": "2003-05-05"}) for i, t in enumerate(songs(53, 8)[::-1])], num(S), S)
case("mixed-tags-and-numbers", [("t%02d.flac" % (i + 1), t if i % 3 else "Track %d" % (i + 1), None) for i, t in enumerate(S)], num(S), S)
case("mixed-tags-no-text", [("t%02d.flac" % (i + 1), t if i % 3 else "Track %d" % (i + 1), None) for i, t in enumerate(S)], None, [t if i % 3 else None for i, t in enumerate(S)])
case("swapped-pair", tagged([S[1], S[0]] + S[2:]), None, [S[1], S[0]] + S[2:])
case("text-order-swapped", tagged([S[1], S[0]] + S[2:]), num(S), [None, None] + S[2:])

# 6. Remarks around titles
S = songs(70, 8)
R = ["%s (with Ann Reed on fiddle)", "%s [first time played]", "%s*", "%s (cuts in)", "%s - tape flip", "%s (Dylan)", "%s w/ Bo Marsh", "%s (nog een keer)"]
case("remarks-on-titles", blank(8), num([r % t for r, t in zip(R, S)]) + "\n* new song\n", S)
R = ["%s (acoustic)", "%s (take 2)", "%s ^", "%s [1]", "%s (false start)", "%s (unknown guest on sax)", "%s (fade out)", "%s (again)"]
case("remarks-on-titles-2", blank(8), num([r % t for r, t in zip(R, S)]) + "\n^ first time since 1990\n[1] with horns\n", S)
R = ["%s (last few seconds missing)", "%s (great version!)", "%s {patched from AUD}", "%s   <- wow", "%s (tease)", "%s //", "// %s", "%s (tape runs out)"]
case("remarks-on-titles-3", blank(8), num([r % t for r, t in zip(R, S)]), S)
P = ["Magpie (Reprise)", "Slow Boat (To Nowhere)", "What's the Matter, Kid?", "10,000 Lanterns", "(Don't) Look Down", "46 Miles", "3-1", "Wake Up!"]
case("titles-with-odd-parts", blank(8), num(P), P)
case("titles-with-odd-parts-named", named(P), None, P)
case("titles-with-commas-set-line", blank(6), "Set 1: Hot Corn, Cold Corn / Magpie / Red, Gold and Gray\nSet 2: Bramble / Slow Boat / Tall Grass\n", ["Hot Corn, Cold Corn", "Magpie", "Red, Gold and Gray", "Bramble", "Slow Boat", "Tall Grass"])
case("foreign-titles", blank(6), num(["Où est la lune", "Ça va mal", "Größenwahn", "El niño perdido", "Água fria", "Trollmors vaggvisa"]), ["Où est la lune", "Ça va mal", "Größenwahn", "El niño perdido", "Água fria", "Trollmors vaggvisa"])
case("medley-line", blank(6), num(S[:4] + ["Medley: Magpie / Bramble", S[5]]), S[:4] + ["Medley: Magpie / Bramble", S[5]])
case("part-numbers", blank(5), num(["Suite Part 1", "Suite Part 2", "Suite Part 3", "Bramble", "Magpie"]), ["Suite Part 1", "Suite Part 2", "Suite Part 3", "Bramble", "Magpie"])

# 7. Titles that say nothing
case("parts-only", [("Part %d.flac" % (i + 1), "Part %d" % (i + 1), 1300) for i in range(3)], None, [None] * 3)
case("set-names-only", [("Set 1.flac", None, 2900), ("Set 2.flac", None, 3300), ("Encore.flac", None, 500)], None, [None] * 3)
case("dates-as-titles", [("t%02d.flac" % (i + 1), "1999-05-0%d" % 5, None) for i in range(6)], None, [None] * 6)
case("new-recording-n", [("New Recording %d.m4a" % (i + 1), None, None) for i in range(6)], None, [None] * 6)
case("new-recording-with-notes", [("New Recording %d.m4a" % (i + 1), None, None) for i in range(6)], num([t.lower() for t in S[:6]], "%d %s"), S[:6], head=False)
case("voice-memo", [("Voice %03d.m4a" % (i + 1), None, None) for i in range(5)], lines(S[:5]), S[:5])
case("side-files", [("Side A.flac", None, 2700), ("Side B.flac", None, 2650)], None, [None] * 2)

# 8. One long file
S = songs(90, 7)
case("one-file-heading-colon", [("01.flac", None, 3440)], "one continuous track:\n" + lines(S), S, files_for=["01.flac"] * 7)
case("one-file-numbered", [("show.flac", None, 3440)], num(S), S, files_for=["show.flac"] * 7)
case("one-file-offsets", [("show.flac", None, 3440)], lines(["%s %s" % (mmss(i * 480), t) for i, t in enumerate(S)]), S, files_for=["show.flac"] * 7, starts=[float(i * 480) for i in range(7)])
case("two-long-files-sets", [("set1.flac", None, 2400), ("set2.flac", None, 1700)], "Set 1\n" + lines(S[:4]) + "\nSet 2\n" + lines(S[4:]), S, files_for=["set1.flac"] * 4 + ["set2.flac"] * 3)

# 9. Text for more than these files
S, Z = songs(95, 6), songs(107, 6)
b, v, c, r, d = header(len(cases))
case("two-nights-in-text", blank(6), f"{b}\n\n{d}\n{v}, {c}, {r}\n" + num(S) + "\n1977-05-02\nFox Theatre, Atlanta, GA\n" + num(Z), S, head=False)
b, v, c, r, d = header(len(cases))
case("text-of-other-night", tagged(S), num(Z), [None] * 6)
case("compliments-and-credits", blank(6), num([f"{t} (Reed/Marsh)" for t in S]), S)
case("german-list", blank(6), "Titelliste:\n" + num(S) + "\nGesamtzeit 41:12\n", S)
case("cdtext-dump", blank(6), lines(['TRACK %02d TITLE "%s"' % (i + 1, t) for i, t in enumerate(S)]), S)
case("nfo-boxed", blank(6), "+-----------------------------+\n" + lines(["|  %02d. %-22s |" % (i + 1, t) for i, t in enumerate(S)]) + "+-----------------------------+\n", S)
case("nfo-boxed-times", blank(6), ".---------------------------------.\n" + lines(["| %02d  %-22s %s |" % (i + 1, t, mmss(200 + 9 * i)) for i, t in enumerate(S)]) + "'---------------------------------'\n", S)
case("names-in-list", [("ml99_%02d.flac" % (i + 1), None, None) for i in range(6)], lines(["ml99_%02d.flac = %s" % (i + 1, t) for i, t in enumerate(S)]), S)
case("two-columns", blank(6), lines(["%d. %-24s %d. %s" % (i + 1, S[i], i + 4, S[i + 3]) for i in range(3)]), S)

json.dump({"cases": cases}, open(OUT, "w"), ensure_ascii=False, indent=0)
print(len(cases), "cases")

# Second round: remarks, set words, labelled names, short DOS names, file = title.
FIRST = len(cases)
S = songs(120, 7)
def put(at, x): return [t + x if i == at else t for i, t in enumerate(S)]
for n, x in enumerate([" (they made us sing it)", " (Marsh cover - whole place lost it)", " (that's what the guy at the desk wrote anyway)", " (again bc the first one the mic cut)", " (we left right after this)", " (he forgot the words lol)"]):
    case("remark-in-brackets-%d" % n, blank(7), num(put(2 + n % 3, x)), S)
case("title-in-brackets-stays", blank(7), num(put(1, " (When the Lights Go Down)")), put(1, " (When the Lights Go Down)"))
case("title-in-brackets-stays-lower", blank(7), num(put(1, " (in the morning)")), put(1, " (in the morning)"))
S = songs(121, 9)
for n, (a, z, e) in enumerate([("one: ", "two: ", "e: "), ("One: ", "Two: ", "Encore: "), ("one - ", "two - ", "encore - "), ("first: ", "second: ", "enc: "), ("Set one: ", "Set two: ", "E: ")]):
    case("sets-in-words-%d" % n, blank(9), a + ", ".join(S[:4]) + "\n" + z + S[4] + " > " + S[5] + ", " + ", ".join(S[6:8]) + "\n" + e + S[8] + "\n", S)
for n, m in enumerate(["enc ", "enc: ", "encore: ", "E: ", "Encore "]):
    case("encore-in-the-line-%d" % n, blank(9), "Set 1: " + ", ".join(S[:4]) + "\nSet 2: " + ", ".join(S[4:8]) + ", " + m + S[8] + "\n", S)
S = songs(122, 8)
for n, f in enumerate(["goldrush%d - %s.wav", "010707t%02d %s.flac", "fieldtrip%d_%s.mp3", "SB%02d. %s.flac", "take-%d %s.wav", "marlowpines %02d - %s.mp3"]):
    case("labelled-names-%d" % n, [(f % (i + 1, t if "_" not in f else t.replace(" ", "_")), None, None) for i, t in enumerate(S)], None, S)
S = songs(123, 8)
def dos(t, k=6): return "".join(ch for ch in t.upper() if ch.isalnum())[:k]
case("dos-names-text", sorted((dos(t) + "~1.MP3", None, None, {"track": i + 1}) for i, t in enumerate(S)), lines(S), S, files_for=[dos(t) + "~1.MP3" for t in S])
case("dos-names-numbered-text", [("%02d%s~1.MP3" % (i + 1, dos(t, 4)), None, None) for i, t in enumerate(S)], num(S), S)
case("dos-names-tags", [("%d%s.MP3" % (i + 1, dos(t, 7)), t, None) for i, t in enumerate(S)], None, S)
case("dos-names-tags-two-digits", [("%02d%s.MP3" % (i + 1, dos(t)), t, None) for i, t in enumerate(S)], None, S)
case("dos-names-tags-text", [("%d%s.MP3" % (i + 1, dos(t, 7)), t, None) for i, t in enumerate(S)], lines(S), S)
S = songs(124, 6)
def said(stems, sep, name, ext="m4a", tag=True):
    case(name, [("%s.%s" % (s, ext), s if tag else None, None, {"track": i + 1}) for i, s in enumerate(stems)], lines([s + sep + t for s, t in zip(stems, S)]), S)
said(["Fleetwood %d" % (i + 1) for i in range(6)], " = ", "file-is-title-equals")
said(["New Recording %d" % (i + 11) for i in range(6)], ": ", "file-is-title-colon")
said(["Memo %02d" % (i + 1) for i in range(6)], " - ", "file-is-title-dash")
said(["porch %d" % (i + 1) for i in range(6)], " = ", "file-is-title-lower", "mp3", False)
said(["REC %03d" % (i + 7) for i in range(6)], " -> ", "file-is-title-arrow", "wav", False)
S = songs(125, 8)
case("one-crowd-file", [("mp99t%02d.flac" % (i + 1), None, None) for i in range(8)], lines(S) + "\nmp99t08 is cut at the start\n", S)
case("strokes-one-line", blank(8), " / ".join(S) + "\n\nsorry about the talkers\n", S)
case("strokes-under-subject", blank(8), " / ".join(S) + "\n\nsee you at the next one\nM\n", S)
W = songs(126, 6) + ["Little Man with a Lantern in His Hand", "Bramble"]
case("offsets-long-title", [("side A.wav", None, 2900)], lines(["%s  %s" % (mmss(i * 330), t) for i, t in enumerate(W)]), W, files_for=["side A.wav"] * 8, starts=[float(i * 330) for i in range(8)])
case("offsets-long-title-last", [("side A.wav", None, 2400)], lines(["%s  %s" % (mmss(i * 330), t) for i, t in enumerate(W[:7])]), W[:7], files_for=["side A.wav"] * 7, starts=[float(i * 330) for i in range(7)])
S = songs(127, 7)
def m3u(files, titles, lead="", path=""): return "#EXTM3U\n" + "".join("#EXTINF:%d,%s%s\n%s%s\n" % (240 + i, lead, t, path, f) for i, (f, t) in enumerate(zip(files, titles)))
def listed(name, stem, lead="", path="", tag=None, k=7):
    f = [(stem % (i + 1), tag, None) for i in range(k)]
    case(name, f, None, S, extra={"list.m3u": m3u([x[0] for x in f], S, lead, path)})
listed("playlist-names", "live-%d.mp3")
listed("playlist-names-with-band", "live-%d.mp3", "Some Band - ")
listed("playlist-names-with-path", "%02d.mp3", "Some Band - ", "C:\\Music\\Live\\")
listed("playlist-names-generic-tags", "Track %02d.mp3", "Some Band - ", "", "Unknown")
case("playlist-says-nothing", blank(7), None, [None] * 7, extra={"list.m3u": m3u(["t%02d.flac" % (i + 1) for i in range(7)], ["t%02d" % (i + 1) for i in range(7)])})
case("offsets-short-side", [("side A.wav", None, 1062)], lines(["%s  %s" % (mmss(s), t) for s, t in zip([0, 175, 320, 410, 542, 631, 750], S)]), S, files_for=["side A.wav"] * 7, starts=[0., 175., 320., 410., 542., 631., 750.])
json.dump({"cases": cases[FIRST:]}, open(OUT.replace("songs-1", "songs-2"), "w"), ensure_ascii=False, indent=0)
print(len(cases) - FIRST, "more")

# Third round: what the titles of one folder share, clocks, chapters, misread letters.
FIRST = len(cases)
def told(name, S, style, tags=False, **k): case(name, [(style(i, t), t if tags else None, None) for i, t in enumerate(S)], None, S, **k)
S = songs(130, 7)
for n, x in enumerate([" (Live Some Town October 96)", " (live at the old mill)", " [Live In Studio 1996]", " (Radio Session)"]):
    told("shared-tail-%d" % n, S, lambda i, t: "%02d %s%s.mp3" % (i + 1, t, x))
case("shared-tail-tags", [("%02d.mp3" % (i + 1), t + " (Live Some Town October 96)", None) for i, t in enumerate(S)], None, S)
case("shared-tail-playlist", blank(7, "x-%d.mp3"), None, S, extra={"a.m3u": m3u(["x-%d.mp3" % (i + 1) for i in range(7)], [t + " (Live Some Town October 96)" for t in S], "Some Band - ")})
S = songs(131, 6)
told("lead-two-ways", S, lambda i, t: "%02d %s%s.mp3" % (i + 1, "Lark__" if i % 3 else "LARK - ", t))
told("lead-two-names", songs(132, 7), lambda i, t: "%02d %s - %s.mp3" % (i + 1, "Iron Lark" if i % 2 else "IL", t))
W = ["Ellington", "Shorter", "Ellington-Tizol", "Monk", "Davis", "Rodgers", "Hart/Rodgers", "arr. Smith"]
S = songs(133, 8)
told("composers-names", S, lambda i, t: "%02d %s (%s).flac" % (i + 1, t, W[i].replace("/", "-")))
case("composers-tags", [("%02d.flac" % (i + 1), "%s (%s)" % (t, W[i]), None) for i, t in enumerate(S)], None, S)
told("composers-most", S, lambda i, t: "%02d %s%s.flac" % (i + 1, t, "" if i == 3 else " (%s)" % W[i].replace("/", "-")))
case("composers-text", blank(8), num(["%s (%s)" % (t, W[i]) for i, t in enumerate(S)]), S)
one = [t + (" (Slow Version)" if i == 2 else " (Part II)" if i == 5 else "") for i, t in enumerate(S)]
case("brackets-on-two-stay", [("%02d %s.flac" % (i + 1, t), None, None) for i, t in enumerate(one)], None, one)
S = songs(134, 6)
told("keys-names", S, lambda i, t: "%02d %s in %s.flac" % (i + 1, t, "GDAGCE"[i]))
told("keys-takes", S, lambda i, t: "%s in %s (tk%d).flac" % (t, "GDAGCE"[i], i + 1))
case("keys-tags", [("%02d.flac" % (i + 1), "%s in %s" % (t, ["G", "D minor", "A", "Bb", "C", "Em"][i]), None) for i, t in enumerate(S)], None, S)
S = songs(135, 7)
clock = [204555, 205210, 210431, 211822, 213640, 214415, 215227]
told("clock-names", S, lambda i, t: "%06d %s.m4a" % (clock[i], t.lower()))
some = [t if i in (1, 3, 5) else None for i, t in enumerate(S)]
case("clock-some-bare", [("%06d%s.m4a" % (clock[i], " " + t.lower() if t else ""), None, None) for i, t in enumerate(some)], None, some)
late = [231512, 232007, 233548, 234402, 235127, 15, 650]
told("clock-past-midnight", S, lambda i, t: "%06d - %s.m4a" % (late[i], t))
S = songs(136, 6)
case("chapters", [("VTS_01_1 - Chapter %02d.wav" % (i + 1), None, None) for i in range(6)], lines(["Ch %02d  %s  %s" % (i + 1, mmss(183 + i * 9), t) for i, t in enumerate(S)]), S)
case("chapters-equals", [("Chapter %d.wav" % (i + 1), None, None) for i in range(6)], lines(["chapter %d = %s" % (i + 1, t) for i, t in enumerate(S)]), S)
case("titles-and-chapters", [("T%02dC%02d.wav" % (1 + i // 4, 1 + i % 4), None, None) for i in range(6)], "Title 1\n" + lines(["  chapter %d = %s" % (i + 1, t) for i, t in enumerate(S[:4])]) + "\nTitle 2\n" + lines(["  chapter %d = %s" % (i + 1, t) for i, t in enumerate(S[4:])]), S)
S = songs(137, 8)
told("bracketed-sides", S, lambda i, t: "[%s] %d. %s.mp3" % ("AB"[i // 4], i % 4 + 1, t))
case("bracketed-sides-text", blank(8), lines(["[%s] %d. %s" % ("AB"[i // 4], i % 4 + 1, t) for i, t in enumerate(S)]), S)
P = ["Czarne słońca", "Wódka", "Żółty liść", "Biała flaga", "Tak długo czekam", "Śmierć w bikini"]
def western(t): return "".join(chr(b) if (b < 0x80 or b >= 0xA0) else bytes([b]).decode("cp1252", "replace") for b in t.encode("cp1250"))
told("polish-as-western", P, lambda i, t: "%02d %s.mp3" % (i + 1, western(t)))
def twice(t): return "".join(bytes([b]).decode("cp1252") if b not in (0x81, 0x8d, 0x8f, 0x90, 0x9d) else chr(b) for b in t.encode())
told("utf8-as-western", P, lambda i, t: "%02d %s.mp3" % (i + 1, twice(t)))
case("utf8-as-western-tags", [("%02d.mp3" % (i + 1), twice(t), None) for i, t in enumerate(P)], None, P)
S = songs(138, 6)
told("glued-lead", S, lambda i, t: "Harbor Lights-%s-(live at the mill).mp3" % t)
told("copies", S, lambda i, t: "%02d %s (Live Some Town 1996)%s.mp3" % (i + 1, t, "(1)" if i == 2 else ""))
json.dump({"cases": cases[FIRST:]}, open(OUT.replace("songs-1", "songs-3"), "w"), ensure_ascii=False, indent=0)
print(len(cases) - FIRST, "in the third")

# Fourth round: lists that a mail program, a scanner, a table or a sentence got hold of.
FIRST = len(cases)
def page(name, S, text, files=None, **k): case(name, files or blank(len(S)), text, S, **k)
S = songs(150, 6)
page("mail-equals-twenty", S, num([t + "=20" for t in S]))
page("full-width-figures", S, lines(["%s．%s" % ("１２３４５６"[i], t) for i, t in enumerate(S)]))
page("eastern-numerals", S, lines(["%s、%s(%d分%02d秒)" % ("一二三四五六"[i], t, 4 + i, 7 * i) for i, t in enumerate(S)]))
page("guillemets", S, lines(["« %s »" % t for t in S]))
page("minutes-in-words", S, lines(["%02d %s %d min %02d" % (i + 1, t, 3 + i, 5 + i) for i, t in enumerate(S)]))
page("wiki-page", S, "=== Set one ===\n" + lines(["# " + t for t in S[:3]]) + "\n=== Set two ===\n" + lines(["# " + t for t in S[3:]]))
page("leaders-to-the-side", S, lines([(t.upper() + " ").ljust(40, ".") + " " + "AAABBB"[i] for i, t in enumerate(S)]))
page("counted-in-words", S, lines(["%s%s" % (["one....", "two....", "three.."][i % 3], t) for i, t in enumerate(S)]))
T = songs(151, 7); T[3] = T[2]
page("one-song-two-files", T, lines(["[01] " + T[0], "[02] " + T[1], "[03+04] " + T[2]] + ["[%02d] %s" % (i + 1, T[i]) for i in range(4, 7)]))
page("one-song-two-files-plain", T, lines(["1. " + T[0], "2. " + T[1], "3&4. " + T[2]] + ["%d. %s" % (i + 1, T[i]) for i in range(4, 7)]))
page("curly-marks", S, lines([S[0] + "{1}", S[1], S[2] + "{2}", S[3], S[4] + "{1,2}", S[5]]) + "\n\n{1} with a fiddler\n{2} first time played")
page("odd-letter-marks", S, lines([S[0] + "Ü", S[1], S[2] + "á", S[3], S[4] + "Üá", S[5]]) + "\n\nÜ long intro\ná a string broke")
page("minus-marks", S, " / ".join([S[0] + " -1", S[1], S[2] + " -2"] + S[3:]) + "\n  -1: K. Stone sings.   -2: fades in.")
page("cut-number", S, lines(["CUT %d   %s" % (i + 1, t) for i, t in enumerate(S)]))
page("file-number", S, ", ".join("file %d %s" % (i + 1, t) for i, t in enumerate(S)))
page("two-columns-from-one", S, "      disc 1                  disc 2\n" + lines(["  %d.    %s   %d.   %s" % (i + 1, S[i].ljust(24), i + 1, S[i + 3]) for i in range(3)]))
page("sides-by-semicolon", S, "Lado A: " + "; ".join(S[:3]) + "\nLado B: " + "; ".join(S[3:]))
page("sides-one-slash", S[:5], "SIDE 1: " + " / ".join(S[:3]) + "\nSIDE 2: " + " / ".join(S[3:5]))
page("lettered-row", S, "  ".join("E%d %s" % (i + 1, t) for i, t in enumerate(S)))
page("roman-in-brackets", S, "(II) " + ", ".join(S[:3]) + " > " + " > ".join(S[3:]))
page("prose-after-colon", S, "Setlist, in order, no breaks marked: " + ", ".join(S) + ". Lost the last two when the battery quit. Tape machine was a borrowed one.")
page("prose-discs", S, "Disc 1 is %s (6:10), %s (8:02) and %s (7:44). Disc 2 is %s (4:10), %s and %s." % tuple(S))
page("json-page", S, '{"set1":["%s"],"encore":["%s"],"mics":"mk41"}' % ('","'.join(S[:4]), '","'.join(S[4:])))
page("talk-under-the-list", S, lines(S) + "\nCan't write more, my hands hurt and it is late.")
page("yaml-tail", S, "tracks:\n" + lines(["  - " + t for t in S]) + "\ncomplete: false")
page("untitled-trio", [None] * 3, "Reed / Marsh / Stone\nAll improvised, no titles. Three parts.")
page("players-under-the-list", S[:4], lines(["%s -- %d:%02d" % (t, 5 + i, 10 + i) for i, t in enumerate(S[:4])]) + "\nT. Reed tp, Z. Marsh as, K. Stone p, G. Hill b, R. Dale dr")
page("small-letters-with-remark", [t.lower() for t in S], "source: mics > preamp > d8\n\n" + lines(["d%dt%02d  %s%s" % (1 + i // 3, 1 + i % 3, t.lower(), "   ** no clean place to cut **" if i == 3 else "") for i, t in enumerate(S)]))
one = [("side a+b.wav", None, 1850)]
ON = dict(files=one, files_for=["side a+b.wav"] * 6)
page("one-file-at-times", S, lines(["%s @ %d:%02d" % (t, 5 * i, 7 * i if i else 0) for i, t in enumerate(S)]), starts=[float(300 * i + 7 * i) for i in range(6)], **ON)
page("one-file-end-of-tape", S[:4], lines(["%02d:%02d  %s" % (6 * i, 5 * i, t) for i, t in enumerate(S[:4])]) + "\n25:10  end of tape", files=one, files_for=["side a+b.wav"] * 4, starts=[float(365 * i) for i in range(4)])
case("disc-and-track-behind-a-letter", [("g%d_%d.flac" % (1 + i // 4, 1 + i % 4), None, None) for i in range(6)], "CD1 : " + " - ".join(S[:4]) + "\nCD2 : " + " - ".join(S[4:]), S)
S = songs(152, 7)
E1 = ["1-01", "1-02", "1-03", "2-01", "2-02", "E-01", "E-02"]
for k, n in enumerate(("%s %s.flac", "%s. %s.mp3", "%s - %s.flac", "%s_%s.flac", "%s-%s.flac")):
    case("encore-dash-%d" % k, [(n % (c, t), None, None) for c, t in zip(E1, S)], None, S)
T = [t for t in S if t]
for k, (a, b) in enumerate(((": ", ", "), (". ", ", "), (") ", " > "), (": ", " / "), (": ", " > "))):
    page("sets-by-number-%d" % k, T, "1" + a + b.join(T[:4]) + "\n2" + a + b.join(T[4:]))
json.dump({"cases": cases[FIRST:]}, open(OUT.replace("songs-1", "songs-4"), "w"), ensure_ascii=False, indent=0)
print(len(cases) - FIRST, "in the fourth")
