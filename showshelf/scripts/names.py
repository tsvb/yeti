#!/usr/bin/env python3
"""Makes Sources/ShowKit/Names/*Data.swift: bands, rooms, towns and song titles that the reader knows by name.

    scripts/names.py extract <mbdump.tar.bz2> <work folder>    keep only the columns needed (about 30 minutes)
    scripts/names.py wikidata <work folder>                    ask Wikidata for more rooms and festivals (a few minutes)
    scripts/names.py build <work folder>                       choose, fold, hash and write the tables

Source: MusicBrainz, https://data.metabrainz.org/pub/musicbrainz/data/fullexport/ , mbdump.tar.bz2 and no other file. That one is CC0
(https://musicbrainz.org/doc/MusicBrainz_Database/Download); tags, ratings and annotations sit in mbdump-derived, which is
non-commercial and never read here. Keep the raw files outside the repository.

Rooms and festivals are filled in from Wikidata's structured data, all of it CC0 (https://www.wikidata.org/wiki/Wikidata:Licensing).

What gets in is decided by how much the source knows about a name, never by looking at a practice set.
"""
import collections, csv, io, os, pathlib, re, subprocess, sys, tarfile, time, urllib.parse, urllib.request

HERE = pathlib.Path(__file__).resolve().parent.parent
# Table: the columns kept (scheme of the export, sequence in SCHEMA_SEQUENCE)
KEEP = {
    "area": [0, 2, 3], "area_alias": [1, 2, 3, 6], "area_type": [0, 1], "iso_3166_1": [0, 1], "iso_3166_2": [0, 1],
    "artist": [0, 2, 10, 11, 13], "artist_alias": [1, 2, 6], "artist_credit_name": [0, 1, 2],
    "place": [0, 2, 3, 5], "place_alias": [1, 2, 6], "place_type": [0, 1],
    "link": [0, 1, 10], "link_type": [0, 4, 5, 6],
    "l_area_area": [1, 2, 3], "l_place_place": [1, 2, 3], "l_event_place": [2, 3], "l_place_recording": [2, 3], "l_place_release": [2, 3], "l_artist_event": [2, 3],
    "recording": [2, 3], "release": [3, 4, 5], "release_group": [0, 2, 3, 4], "release_group_secondary_type_join": [0, 1],
}


def extract(dump, work):
    work.mkdir(parents=True, exist_ok=True)
    unpack = subprocess.Popen(["lbzip2", "-n", "3", "-dc", dump], stdout=subprocess.PIPE)
    with tarfile.open(fileobj=unpack.stdout, mode="r|") as tar:
        for member in tar:
            name = member.name.split("/")[-1]
            if member.name in ("COPYING", "README", "TIMESTAMP", "SCHEMA_SEQUENCE"):
                (work / name).write_bytes(tar.extractfile(member).read())
            elif member.name == "mbdump/" + name and name in KEEP:
                cols = KEEP[name]
                with open(work / (name + ".part"), "wb") as out:
                    for l in tar.extractfile(member):
                        f = l.rstrip(b"\n").split(b"\t")
                        out.write(b"\t".join([f[c] for c in cols]) + b"\n")
                os.rename(work / (name + ".part"), work / name)
                print(name, (work / name).stat().st_size, flush=True)
            if all((work / k).exists() for k in KEEP): break
    unpack.kill()



# MARK: Wikidata

# Music venue, theater, concert hall, nightclub, arena, music festival, opera house, amphitheater, performing arts center, stadium
KINDS = ["Q8719053", "Q24354", "Q1060829", "Q622425", "Q641226", "Q868557", "Q153562", "Q54831", "Q57660343", "Q483110"]
TONGUES = ("en", "mul", "de", "fr", "es", "it", "nl", "sv", "da", "nb", "pt", "pl", "fi", "cs", "ja", "ru")


def ask(query, tries=(5, 30, 90, None)):
    """One question at a time, with a pause after each."""
    for wait in tries:
        try:
            r = urllib.request.Request("https://query.wikidata.org/sparql", urllib.parse.urlencode({"query": query}).encode(), {"User-Agent": "name-list-builder/1.0", "Accept": "text/csv"})
            with urllib.request.urlopen(r, timeout=120) as f: out = list(csv.reader(io.StringIO(f.read().decode())))[1:]
            time.sleep(1.5)
            return [[x.replace("http://www.wikidata.org/entity/", "") for x in row] for row in out]
        except OSError as e:
            if wait is None: raise
            print("again after", e, flush=True); time.sleep(wait)


def wikidata(work):
    where = collections.defaultdict(set)
    for k in KINDS:
        for v, a in ask(f"SELECT DISTINCT ?v ?a WHERE {{ ?v wdt:P31/wdt:P279* wd:{k} . ?v wdt:P131|wdt:P276 ?a }}"): where[v].add(a)
        print(k, len(where), flush=True)
    def each(ids, n, query):
        """Asks about many things, n at a time, or half as many when that is too much for the service."""
        line = [sorted(ids)[i:i + n] for i in range(0, len(ids), n)]
        while line:
            some = line.pop(0)
            try: yield from ask(query.replace("SOME", " ".join("wd:" + x for x in some)), tries=(5, None))
            except OSError:
                if len(some) < 2: raise
                line[:0] = [some[:len(some) // 2], some[len(some) // 2:]]
    names = collections.defaultdict(list)
    tongues = ",".join(f'"{t}"' for t in TONGUES)
    for v, n in each(where, 400, f"SELECT DISTINCT ?v (STR(?l) AS ?n) WHERE {{ VALUES ?v {{ SOME }} ?v rdfs:label ?l FILTER(LANG(?l) IN ({tongues})) }}"): names[v].append(n)
    print("names", len(names), flush=True)
    for v, n in each(where, 400, "SELECT DISTINCT ?v (STR(?l) AS ?n) WHERE { VALUES ?v { SOME } ?v skos:altLabel ?l FILTER(LANG(?l) IN (\"en\",\"mul\")) }"): names[v].append(n)
    # What a room's area is called, itself and all it lies in, with the codes of states and countries
    up, facts, new = collections.defaultdict(set), {}, {a for s in where.values() for a in s}
    while new:
        for a, u in each(new, 500, "SELECT DISTINCT ?a ?u WHERE { VALUES ?a { SOME } ?a wdt:P131 ?u }"): up[a].add(u)
        for a, n, state, land in each(new, 500, "SELECT DISTINCT ?a (STR(?l) AS ?n) ?s ?c WHERE { VALUES ?a { SOME } ?a rdfs:label ?l FILTER(LANG(?l) = \"en\") OPTIONAL { ?a wdt:P300 ?s } OPTIONAL { ?a wdt:P297 ?c } }"): facts[a] = (n, state, land)
        new = {u for a in new for u in up[a]} - up.keys() - facts.keys()
        print("areas", len(facts), flush=True)
    def above(a):
        seen, line = {a}, [a]
        while line:
            line = list({u for x in line for u in up[x]} - seen); seen.update(line)
        return [facts[x] for x in seen if x in facts]
    areas = {a: above(a) for s in where.values() for a in s}
    with open(work / "wikidata.part", "w", encoding="utf-8") as out:
        for v in sorted(where, key=lambda v: int(v[1:])):
            around = {x for a in where[v] for x in areas.get(a, [])}
            towns = sorted({n for n, s, c in around if not s and not c}); codes = sorted({s for _, s, _ in around if s} | {c for _, _, c in around if c})
            if names[v] and towns: out.write("\t".join("|".join(x.replace("|", " ").replace("\t", " ") for x in f) for f in (sorted(set(names[v])), towns, codes)) + "\n")
    os.rename(work / "wikidata.part", work / "wikidata")


# MARK: reading and folding

def rows(work, name):
    with open(work / name, encoding="utf-8") as f:
        for l in f:
            yield [None if x == "\\N" else x if "\\" not in x else x.replace("\\\\", "\\") for x in l.rstrip("\n").split("\t")]


def keys(names, kind):
    """Every name as the reader folds it. The reader does it, so that the two can never differ."""
    names = list(names)
    text = "\n".join(n.replace("\n", " ").replace("\r", " ") for n in names) + "\n"
    out = subprocess.run([HERE / ".build/release/showsort", "keys", kind], input=text, capture_output=True, text=True, check=True).stdout.split("\n")
    assert len(out) == len(names) + 1, (len(out), len(names))
    return dict(zip(names, out))


MASK = (1 << 64) - 1
def digest(key, seed=0xCBF29CE484222325):
    h = seed
    for c in key.encode(): h = ((h ^ c) * 0x100000001B3) & MASK
    h = ((h ^ (h >> 33)) * 0xFF51AFD7ED558CCD) & MASK
    h = ((h ^ (h >> 33)) * 0xC4CEB9FE1A85EC53) & MASK
    return h ^ (h >> 33)


def six(n, count):
    """Six bits a letter, from "#" on, leaving out the backslash."""
    return "".join(chr(v + 35 if v < 57 else v + 36) for v in ((n >> (6 * i)) & 63 for i in reversed(range(count))))


def shelve(entries):
    """entries: (hash, text). Returns the records in order and where each shelf begins."""
    entries = sorted(entries, key=lambda e: e[0])  # stable: the order of one name's towns stays
    bits = max(4, (len(entries) // 6).bit_length() - 1 if entries else 4)
    starts, body = [0] * ((1 << bits) + 1), []
    for h, text in entries:
        starts[(h >> (64 - bits)) + 1] += 1
        body.append(six((h >> (40 - bits)) & 0xFFFFFF, 4) + text)
    for i in range(1 << bits): starts[i + 1] += starts[i]
    return "".join(body), "".join(six(s, 4) for s in starts)


def write(name, note, **tables):
    out = "// Written by scripts/names.py from MusicBrainz core data (CC0); don't edit.\n/// " + note + "\nextension NameTables {\n"
    for k, v in tables.items():
        v = v.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
        out += f'    static let {k}: {"String" if k == "landRows" else "StaticString"} = "{v}"\n'
    path = HERE / f"Sources/ShowKit/Names/{name}Data.swift"
    path.write_text(out + "}\n", encoding="utf-8")
    print(name, {k: len(v.encode()) for k, v in tables.items()}, flush=True)


# MARK: choosing

STATES = {"US": "USA", "CA": "Canada", "AU": "Australia"}
KINGDOM = {"England", "Scotland", "Wales", "Northern Ireland"}


class World:
    """Areas: what each is called, what it lies in, and which of them are towns."""
    def __init__(self, work):
        kinds = dict(rows(work, "area_type"))
        self.name, self.kind = {}, {}
        for i, n, t in rows(work, "area"): self.name[i] = n; self.kind[i] = kinds.get(t)
        self.code = {}
        for table in ("iso_3166_1", "iso_3166_2"):
            for a, c in rows(work, table): self.code.setdefault(a, c)
        within = {l for l, t, ended in rows(work, "link") if t == PART_OF and ended != "t"}
        self.up = collections.defaultdict(list)
        for link, a, b in rows(work, "l_area_area"):
            if link in within: self.up[b].append(a)
        for v in self.up.values(): v.sort(key=int)
        self.towns = {a for a, k in self.kind.items() if k in ("City", "Municipality")}

    def above(self, a):
        """Itself and everything it lies in, nearest first."""
        seen, line = [a], [a]
        while line:
            line = [u for x in line for u in self.up.get(x, []) if u not in seen]
            for u in line:
                if u not in seen: seen.append(u)
        return seen

    def town(self, a):
        return next((x for x in self.above(a) if self.kind[x] == "City"), None) or next((x for x in self.above(a) if self.kind[x] == "Municipality"), None)

    def land(self, a):
        region = country = None
        for x in self.above(a):
            c = self.code.get(x, "")
            if self.kind[x] == "Country" and not country: country = self.name[x]
            elif self.name[x] in KINGDOM: country = self.name[x]
            elif "-" in c and c[:2] in STATES and not region: region = c[3:]
        return region or "", country or ""


SPEAKING = {"United States", "Canada", "Australia", "New Zealand", "Ireland", "England", "Scotland", "Wales", "Northern Ireland"}
# "(live, 1977-05-08: …)", "[remix]" and what joins two songs in one track
ASIDE = re.compile(r"\s*[(\[][^)\]]*[)\]]")
SEGUE = re.compile(r"\s*(?:->|>|→|/|;)\s*|\s+(?:–|—)\s+")
PART_OF = "118734"  # replaced below by the link type's own number


def level(n, steps):
    return sum(n >= s for s in steps)


def build(work):
    global PART_OF
    PART_OF = next(i for i, a, b, name in rows(work, "link_type") if (a, b, name) == ("area", "area", "part of"))
    world = World(work)

    # How much is known of each: shows at a room, records by a band
    shows = collections.Counter(p for _, p in rows(work, "l_event_place"))
    for t in ("l_place_recording", "l_place_release"): shows.update(p for p, _ in rows(work, t))
    credit = collections.defaultdict(list)
    for c, _, a in rows(work, "artist_credit_name"): credit[c].append(a)
    live = {g for g, t in rows(work, "release_group_secondary_type_join") if t == "6"}
    records, stage = collections.Counter(), collections.Counter()
    for g, _, c, _ in rows(work, "release_group"):
        for a in credit[c]:
            records[a] += 1
            if g in live: stage[a] += 1
    for c, _, status in rows(work, "release"):
        if status == "3":
            for a in credit[c]: stage[a] += 1
    played = collections.Counter(a for a, _ in rows(work, "l_artist_event"))

    fame = lambda a: level(records[a] + 2 * min(stage[a], 50) + min(played[a], 50), (4, 20, 80))

    # Songs. Sorting on disk keeps some forty million recordings out of memory.
    pairs = work / "pairs"
    if not pairs.exists():
        with open(work / "titles", "w", encoding="utf-8") as out:
            for t, c in rows(work, "recording"):
                if not credit[c]: continue
                for bit in SEGUE.split(ASIDE.sub("", t)):
                    if bit.strip() and len(bit) < 90: out.write(f"{credit[c][0]}\t{bit.strip()}\n")
        subprocess.run(f"{HERE}/.build/release/showsort keys pairs < titles | LC_ALL=C sort -S 1500M -T . | uniq -c | sed 's/^ *//' > pairs.part && mv pairs.part pairs && rm titles", shell=True, cwd=work, check=True)
    def each():
        with open(pairs, encoding="utf-8") as f:
            for l in f:
                n, _, rest = l.rstrip("\n").partition(" ")
                a, _, k = rest.partition("\t")
                if len(k) > 1 and not k.replace(" ", "").isdigit(): yield int(n), a, k
    sung = collections.Counter(k for n, a, k in each() if n > 1 or fame(a))
    word = collections.Counter(w for k in sung for w in k.split())
    print("titles", len(sung), "words", len(word), flush=True)

    # Towns
    artists = {i: (n, kind, area) for i, n, kind, area, _ in rows(work, "artist") if i != "1" and n[0] != "["}  # not "Various Artists", "[unknown]"
    weight = collections.Counter()
    districts = set()
    places = {}
    kinds = dict(rows(work, "place_type"))
    for p, n, kind, area in rows(work, "place"):
        if area is None or kinds.get(kind) == "Pressing plant" or kinds.get(kind) == "Studio" and not shows[p]: continue
        t = world.town(area)
        if not t: continue
        d = [x for x in world.above(area) if world.kind[x] == "District"]
        places[p] = (n, kinds.get(kind), [t] + d)
        districts.update(d)
        for x in [t] + d: weight[x] += 2 + min(shows[p], 100)
    for n, kind, area in artists.values():
        if area and (t := world.town(area)): weight[t] += 1
    towns = [t for t in world.towns | districts if weight[t] or world.land(t)[1] in SPEAKING]
    towns.sort(key=lambda t: (-weight[t], int(t)))
    number = {t: i for i, t in enumerate(towns)}
    called = collections.defaultdict(list)
    for t in towns: called[t].append(world.name[t])
    for a, n, _, kind in rows(work, "area_alias"):
        if a in number and kind != "3": called[a].append(n)
    fold = keys({n for v in called.values() for n in v}, "plain")
    town_keys = {t: dict.fromkeys(k for n in called[t] if len((k := fold[n]).encode()) > 2) for t in towns}
    lands, land_of, text, offsets, at = {}, {}, [], [], 0
    for t in towns:
        row = six(lands.setdefault(world.land(t), len(lands)), 2) + six(level(weight[t], (3, 40, 500)), 1) + world.name[t].replace("\n", " ") + "\n"
        offsets.append(six(at, 4)); text.append(row); at += len(row.encode())
    entries = [(digest(k), six(number[t], 3)) for t in towns for k in town_keys[t]]
    body, index = shelve(entries)
    write("Towns", f"{len(towns)} towns under {len(entries)} names", townRecords=body, townIndex=index, townRows="".join(text), townOffsets="".join(offsets), landRows="\n".join(f"{r}|{c}" for r, c in lands))
    town_words = {k for t in towns if weight[t] > 2 for k in town_keys[t]}

    def everyday(k):
        """A phrase that means something without being this name."""
        w = [x for x in k.split() if x not in ("the", "a", "and", "of")]
        return k in town_words or sung[k] >= 5 or len(w) < 2 and (not w or word[w[0]] >= 200) or all(word[x] >= 6000 for x in w)

    # Bands
    names = collections.defaultdict(list)
    listed = {a for a in artists if fame(a) or stage[a] or records[a] >= 2}
    for a in listed: names[a].append(artists[a][0])
    for a, n, kind in rows(work, "artist_alias"):
        if a in listed and fame(a) and kind in ("1", None): names[a].append(n)
    fold = keys({n for v in names.values() for n in v}, "band")
    best = {}
    for a in listed:
        for n in names[a]:
            k = fold[n]
            if len(k.encode()) > 1: best[k] = max(best.get(k, 0), fame(a))
    body, index = shelve([(digest(k), six(f | (4 if everyday(k) else 0), 1)) for k, f in best.items()])
    write("Bands", f"{len(listed)} bands and performers under {len(best)} names", bandRecords=body, bandIndex=index)

    # Rooms
    room_names = collections.defaultdict(list)
    for p, (n, _, _) in places.items():
        room_names[p].append(n)
        for cut in (", ", " (", " - "):
            if cut in n: room_names[p].append(n.split(cut)[0])
    for p, n, _ in rows(work, "place_alias"):
        if p in places: room_names[p].append(n)
    # Wikidata's, each in the town of that name that lies in the same state or country
    by_key = collections.defaultdict(list)
    for t in towns:
        for k in town_keys[t]: by_key[k].append(t)
    codes = {t: {world.code[x] for x in world.above(t) if x in world.code} for t in towns}
    found = [[f.split("|") for f in r] for r in rows(work, "wikidata")]
    fold = keys({t for _, at, _ in found for t in at}, "plain")
    for i, (called_, at, lie) in enumerate(found):
        states = {c for c in lie if c[:3] in ("US-", "CA-", "AU-")}
        where = [t for a in at for t in by_key[fold[a]] if codes[t] & (states or set(lie))]
        if not where: continue
        places[f"w{i}"] = (called_[0], None, where[:4])
        for n in called_:
            room_names[f"w{i}"].append(n)
            for cut in (", ", " ("):
                if cut in n: room_names[f"w{i}"].append(n.split(cut)[0])
    fold = keys({n for v in room_names.values() for n in v}, "room")
    # "Theatre", "Hall", "Arena": last words that so many share say what a room is, not which. People leave them out.
    last = collections.Counter(k.split()[-1] for k in {fold[n] for v in room_names.values() for n in v} if " " in k)
    rooms, short = {}, {}
    for p, (_, kind, where) in places.items():
        for n in room_names[p]:
            k = fold[n]
            if len(k.encode()) < 3: continue
            w = k.split()
            cut = " ".join(w[:-1]) if len(w) > 1 and last[w[-1]] >= 60 else ""
            for t in where:
                if t not in number: continue
                rooms[k, number[t]] = rooms.get((k, number[t]), False) or shows[p] > 0
                if len(cut) > 3 and last[w[-2]] < 60 and shows[p]: short[cut, number[t]] = True
    for r in short.keys() - rooms.keys(): rooms[r] = False
    plain = {k: everyday(k) or best.get(k, 0) > 0 for k, _ in rooms}
    plain.update({k: True for k, t in short if not any((k, u) in rooms and (k, u) not in short for u in (t,))})
    body, index = shelve([(digest(k), six(t, 3) + six((1 if plain[k] else 0) | (2 if on else 0), 1)) for (k, t), on in sorted(rooms.items())])
    write("Rooms", f"{len(places)} rooms, {len(rooms)} names in their towns", roomRecords=body, roomIndex=index)

    # Songs of bands that play them on a stage, and titles that several have used
    own_key = keys({artists[a][0] for a in listed if fame(a)}, "band")
    theirs = {digest(k, digest(own_key[artists[a][0]])) for n, a, k in each() if a in listed and n > 2 and stage[a] > 9 and fame(a) > 1}
    body, index = shelve([(h, "") for h in sorted(theirs)])
    write("Songs", f"{len(theirs)} titles, each with its band", songRecords=body, songIndex=index)
    common = [k for k, n in sung.items() if n >= 6]
    body, index = shelve([(digest(k), "") for k in common])
    write("Titles", f"{len(common)} titles that six or more performers have recorded", titleRecords=body, titleIndex=index)


if __name__ == "__main__":
    if sys.argv[1:2] == ["extract"]: extract(sys.argv[2], pathlib.Path(sys.argv[3]))
    elif sys.argv[1:2] == ["wikidata"]: wikidata(pathlib.Path(sys.argv[2]))
    elif sys.argv[1:2] == ["build"]: build(pathlib.Path(sys.argv[2]).resolve())
    else: sys.exit(__doc__)
