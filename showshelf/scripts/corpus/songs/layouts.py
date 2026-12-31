"""Made-up shows whose song lists are written in random mixes of style. layouts-1 is for work; each later file uses styles the ones before never show."""
import importlib.util, json, os, random
HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("make", os.path.join(HERE, "make.py"))
make = importlib.util.module_from_spec(spec); spec.loader.exec_module(make)
OUT = os.path.join(HERE, "../../../Tests/ShowKitTests/Corpus/")
mmss = make.mmss
ROMAN = "i ii iii iv v vi vii viii ix x xi xii xiii xiv xv xvi xvii xviii xix xx".split()
WORDS = "one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty".split()

# Leads: count (from 0) to text
LEADS = [
    [lambda i: "", lambda i: f"{i+1}. ", lambda i: f"{i+1:02d} ", lambda i: f"{i+1}) ", lambda i: f"[{i+1}] ", lambda i: f"{i+1:02d} - ", lambda i: f"#{i+1} ", lambda i: "- ", lambda i: f"Track {i+1}: "],
    [lambda i: f"no. {i+1} / ", lambda i: f"{ROMAN[i].upper()}. ", lambda i: f"{WORDS[i]}: ", lambda i: f"<{i+1}> ", lambda i: f"song{i+1:02d}= ", lambda i: f"{chr(97+i)}) ", lambda i: f"({i+1}/{{n}}) ", lambda i: "o  ", lambda i: f"T{i+1}_"],
    [lambda i: f"{i+1}// ", lambda i: f"Song no.{i+1} ", lambda i: f"{ROMAN[i]}) ", lambda i: f"0{i+1}| " if i < 9 else f"{i+1}| ", lambda i: f"{i+1}°  ", lambda i: "~~ ", lambda i: f"{WORDS[i].title()} - ", lambda i: f"cut{i+1:02d}: "],
]
TAILS = [
    [None, None, " (%s)", " %s", " [%s]", "\t%s", " - %s"],
    [None, " ......... %s", " // %s", " = %s", " <%s>", " @%s", " ~%s min"],
    [None, " | %s", " (time: %s)", " ... %s", " {{%s}}", ", %s", " %s mins"],
]
SEPS = [["\n", "\n", "\n", "\n", ", ", " > ", " / "], ["\n", "\n", "\n", "; ", " | ", " * ", " + ", "\n\n", " -- "], ["\n", "\n", "\n", " ~ ", " :: ", " .. ", " • ", "\t", " => "]]
HEADS = [
    [None, "Set {s}:", "SET {s}", "Disc {s}", "== Set {s} =="],
    [None, "part {s} ~", "[[ {s} ]]", "<< half no. {s} >>", "* * * {s} * * *"],
    [None, "-- side {s} --", "first/second half, {s}:", "{s}. PART", "~~~ {s} ~~~"],
]
ABOVE = [["", "", "Source: SBD > DAT > FLAC", "Taped by a friend from the balcony.", "Setlist:"], ["", "heard it twice this week and it still holds up", "what they played, as far as I could tell", "~ the songs ~", "copy 2 of 5, blue label"], ["", "played straight through, hardly a word between songs", "(from memory)", "this is the good copy", "Titles:"]]
BELOW = [["", "", "Enjoy!", "Thanks to everyone who helped.", "Notes: small dropout near the end."], ["", "that's all the tape has", "my dog barks around the middle, sorry", "swap list on request, be kind", "K. Stone sat in late in the night"], ["", "~ fin ~", "came home at three", "mail me if I got one wrong", "Two spare blanks for whoever wants this."]]
NOTES = [["", " (with K. Stone)", " *", " [tease of Bramble]"], ["", " <- best one", " {{long intro}}", " (!!)", " -- slow version"], ["", " [!]", " / best ever /", " ... wow", " (K. Stone sings)"]]

def show(k, r, half):
    pick = lambda table: r.choice(table[half] if half and r.random() < 0.8 else table[0]) if half else r.choice(table[0])
    n = r.randint(4, 15)
    S = r.sample(make.POOL, n)
    lengths = [r.randint(150, 900) for _ in S]
    lead, tail, sep, head, above, below, note = (pick(t) for t in (LEADS, TAILS, SEPS, HEADS, ABOVE, BELOW, NOTES))
    if half and all(x in t[0] for x, t in ((lead, LEADS), (tail, TAILS), (sep, SEPS), (head, HEADS))): lead = r.choice(LEADS[half])
    case = r.choice([str, str, str, str.lower, str.upper])
    if "\n" not in sep: tail = tail if tail in (None, " (%s)", " [%s]", " <%s>") else None; note = ""
    if sep == " / " and "/" in lead(0): sep = "\n"
    cut = r.randint(2, n - 2) if head and n > 5 else None
    again = cut is not None and r.random() < 0.4
    marked = set(r.sample(range(n), min(n, r.choice([1, 2])))) if note else set()
    out, body = [], []
    for i, t in enumerate(S):
        if cut and i in (0, cut):
            if body: out.append(sep.join(body)); body = []
            if out: out.append("")
            out.append(head.replace("{s}", "1" if i == 0 else "2"))
        c = i - cut if again and i >= cut else i
        body.append(lead(c).replace("{n}", str(n)) + case(t) + (note.replace("{{", "{").replace("}}", "}") if i in marked else "") + ((tail % mmss(lengths[i])) if tail else ""))
    out.append(sep.join(body))
    text = (above + "\n\n" if above else "") + "\n".join(out) + ("\n\n" + below if below else "") + "\n"
    names = r.choice(["t%02d.flac", "%02d.flac", "track%02d.mp3", "rec_%03d.wav", "xx%02d.flac"])
    make.case(f"layout-{half + 1}-{k:03d}", make.blank(n, names, lengths), text, S, k=k)

for half, count in ((0, 120), (1, 120), (2, 120)):
    del make.cases[:]
    r = random.Random(4100 + half)
    for k in range(count): show(k, r, half)
    json.dump({"cases": make.cases}, open(OUT + f"layouts-{half + 1}.json", "w"), ensure_ascii=False, indent=0)
