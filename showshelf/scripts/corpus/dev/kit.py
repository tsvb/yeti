"""Assembles hand-written cases into the corpus JSON: sizes, hashes, lengths and tags only.

In file names and text bodies, «Title» marks what a careful stranger should read as a song title. The marks are
removed from the case and collected for the answer. «as written|as it should read» records a corrected title.
"""
import base64, hashlib, json, os, random, re

CASES = []
MARK = re.compile(r"«([^»|]*)(?:\|([^»]*))?»")
PREFIX = {"shorten": "shorten", "wav": "wav", "aiff": "aiff", "alac": "alac", "aac": "aac", "mp3": "mp3",
          "vorbis": "vorbis", "opus": "opus", "wavpack": "wavpack", "ape": "ape", "dsd": "dsd"}
RATIO = {"flac": .58, "shorten": .63, "alac": .6, "wavpack": .57, "ape": .55, "wav": 1, "aiff": 1, "dsd": 1}


TALK = {"intro", "outro", "crowd", "banter", "tuning", "talk", "interview", "encore break", "announcement", "ansage",
        "countdown", "band introductions", "dj outro", "dj intro", "introduction"}


def strip(s):
    return MARK.sub(lambda m: m.group(1), s)


def titles(s):
    return [(m.group(2) if m.group(2) is not None else m.group(1)) or None for m in MARK.finditer(s)]


def lines(s):
    return [x.strip() for x in s.strip().splitlines() if x.strip()]


def seq(pattern, counts):
    """seq("gd77d{d}t{t:02}.shn", [8, 7]); {n} counts straight through."""
    out, n = [], 0
    for d, k in enumerate(counts, 1):
        for t in range(1, k + 1):
            n += 1
            out.append(pattern.format(d=d, t=t, n=n))
    return out


def clock(s):
    """'5:12 1:02:03' -> seconds."""
    out = []
    for w in s.split():
        v = 0
        for p in w.split(":"):
            v = v * 60 + int(p)
        out.append(v)
    return out


class Case:
    def __init__(self, name):
        self.name, self.files, self.shows, self.loose_files = name, [], [], None
        self.rng = random.Random(name)

    def _add(self, f):
        assert f["path"] not in [x["path"] for x in self.files], (self.name, f["path"])
        assert "«" not in f["path"], f["path"]
        self.files.append(f)

    def audio(self, folder, names, codec="flac", rate=44100, bits=16, ch=2, secs=None, span=(150, 620), kbps=None,
              delay=True, nohash=False, **tags):
        names = lines(names) if isinstance(names, str) else list(names)
        got = [t for x in names for t in titles(x)]
        if isinstance(tags.get("title"), list):
            tagged = [t for x in tags["title"] for t in titles(x or "")]
            got = got or tagged
            tags["title"] = [strip(x) if x else None for x in tags["title"]]
        lossy = codec in ("mp3", "aac", "vorbis", "opus")
        for i, raw in enumerate(names):
            nm = strip(raw)
            path = f"{folder}/{nm}" if folder else nm
            s = secs[i] if secs else self.rng.uniform(*span)
            frames = int(s * rate)
            if not lossy and rate == 44100:
                frames = frames // 588 * 588
            h = hashlib.md5(f"{self.name}|{path}|{frames}".encode()).hexdigest()
            a = {"codec": codec, "sampleRate": rate, "channels": ch}
            if not lossy:
                a["bitDepth"] = bits
            a["frames"] = frames
            if codec == "mp3" and delay:
                a["encoderDelay"], a["encoderPadding"] = 1105, 1152 - (frames + 1105) % 1152
            if codec == "aac" and delay:
                a["encoderDelay"], a["encoderPadding"] = 2112, 1024 - (frames + 2112) % 1024
            if not nohash:
                a["audioHash"] = h if codec == "flac" else f"{PREFIX[codec]}:{h}"
            t = {"other": {}, "hasPicture": False}
            for k, v in tags.items():
                if k == "track" and v is True:
                    v = i + 1
                if isinstance(v, (list, tuple)):
                    v = v[i]
                if v is None:
                    continue
                t["hasPicture" if k == "pic" else k] = v
            a["tags"] = t
            if lossy:
                size = int(s * (kbps or {"mp3": 192, "aac": 256, "vorbis": 160, "opus": 128}[codec]) * 125) + 4096
            else:
                size = int(s * rate * ch * bits / 8 * RATIO[codec] * self.rng.uniform(.9, 1.1 if RATIO[codec] < 1 else .9001)) + 8192
                if codec in ("wav", "aiff"):
                    size = frames * ch * bits // 8 + 44
            self._add({"path": path, "size": size, "audio": a})
        return got

    def copy(self, src, dst, names=None, only=None, codec=None, ext=None, kbps=192, **tags):
        """The same recording again: same hash in the same codec, a fresh one after a transcode."""
        old = [f for f in self.files if f.get("audio") and os.path.dirname(f["path"]) == src]
        old = old[only] if only else old
        names = lines(names) if isinstance(names, str) else names
        for i, f in enumerate(old):
            a = json.loads(json.dumps(f["audio"]))
            nm = names[i] if names else os.path.basename(f["path"])
            size = f["size"]
            if codec and codec != a["codec"]:
                if ext and not names:
                    nm = os.path.splitext(nm)[0] + "." + ext
                a["codec"] = codec
                h = hashlib.md5(f"{self.name}|{dst}|{nm}".encode()).hexdigest()
                a["audioHash"] = h if codec == "flac" else f"{PREFIX[codec]}:{h}"
                if codec in ("mp3", "aac"):
                    a.pop("bitDepth", None)
                    size = int(a["frames"] / a["sampleRate"] * kbps * 125) + 4096
                    d = 1105 if codec == "mp3" else 2112
                    b = 1152 if codec == "mp3" else 1024
                    a["encoderDelay"], a["encoderPadding"] = d, b - (a["frames"] + d) % b
            for k, v in tags.items():
                if k == "track" and v is True:
                    v = i + 1
                if isinstance(v, (list, tuple)):
                    v = v[i]
                k = "hasPicture" if k == "pic" else k
                if v is None:
                    a["tags"].pop(k, None)
                else:
                    a["tags"][k] = v
            self._add({"path": f"{dst}/{strip(nm)}" if dst else strip(nm), "size": size, "audio": a})

    def text(self, path, body, enc="utf-8", eol="\r\n", raw=False):
        got = titles(body)
        s = strip(body)
        if not raw:
            s = s.strip("\n") + "\n"
        b = s.replace("\n", eol).encode(enc)
        f = {"path": path, "size": len(b)}
        if enc in ("utf-8", "ascii"):
            f["textString"] = b.decode()
        else:
            f["textBase64"] = base64.b64encode(b).decode()
        self._add(f)
        return got

    def sums(self, folder, name, kind="ffp", names=None, only=None, where=None):
        """md5 / ffp / st5 lists. `names` = the names the files had before somebody renamed them."""
        fs = [f for f in self.files if f.get("audio") and os.path.dirname(f["path"]) == folder]
        fs = fs[only] if only else fs
        out = []
        for i, f in enumerate(fs):
            nm = names[i] if names else os.path.basename(f["path"])
            h = f["audio"]["audioHash"].split(":")[-1]
            m = hashlib.md5((f["path"] + h).encode()).hexdigest()
            out.append({"ffp": f"{nm}:{h}", "md5": f"{m} *{nm}", "st5": f"{h}  [shntool]  {nm}"}[kind])
        where = folder if where is None else where
        self.text(f"{where}/{name}" if where else name, "\n".join(out))

    def junk(self, *paths, size=6148):
        for p in paths:
            self._add({"path": p, "size": size if p.endswith(("DS_Store", "db")) else self.rng.randint(20000, 900000)})

    def show(self, folders, band, date, venue=None, city=None, region=None, songs=None, dup=None, check=True, **more):
        folders = [folders] if isinstance(folders, str) else folders
        n = len([f for f in self.files if f.get("audio") and os.path.dirname(f["path"]) in folders])
        if more.get("files"):
            n = len(more["files"])
            have = [f["path"] for f in self.files]
            assert all(p in have for p in more["files"]), (self.name, more["files"])
        assert n, (self.name, folders, "no audio there")
        if check and songs is not None:
            assert len(songs) == n, (self.name, folders, f"{len(songs)} songs, {n} files", songs)
        if songs is not None and all(s is None for s in songs):
            songs = None
        a = {"folders": folders, "band": band, "date": date, "venue": venue, "city": city, "region": region,
             "songs": songs, "duplicateOf": dup}
        talk = [i for i, x in enumerate(songs or []) if x and x.lower() in TALK]
        if talk:
            a["notSongs"] = talk
        a.update({k: v for k, v in more.items() if v is not None})
        self.shows.append(a)

    def paths(self, folder, only=None):
        p = [f["path"] for f in self.files if f.get("audio") and os.path.dirname(f["path"]) == folder]
        return p[only] if only else p

    def loose(self, *paths):
        self.loose_files = list(paths)


def case(name):
    def wrap(fn):
        assert name not in [c.name for c in CASES], name
        c = Case(name)
        fn(c)
        CASES.append(c)
        return fn
    return wrap


def dump(path):
    out = []
    for c in CASES:
        a = {"shows": c.shows}
        if c.loose_files:
            a["loose"] = c.loose_files
        c.files.sort(key=lambda f: f["path"])
        out.append({"name": c.name, "files": c.files, "answer": a})
    j = lambda x: json.dumps(x, ensure_ascii=False)
    body = []
    for c in out:  # one file or show per line, so a diff can be read
        extra = f',"loose":{j(c["answer"]["loose"])}' if "loose" in c["answer"] else ""
        body.append(f'{{"name":{j(c["name"])},"files":[\n' + ",\n".join(map(j, c["files"])) + '\n],"answer":{"shows":[\n'
                    + ",\n".join(map(j, c["answer"]["shows"])) + f"\n]{extra}}}}}")
    with open(path, "w", encoding="utf-8") as f:
        f.write('{"cases":[\n' + ",\n".join(body) + "\n]}\n")
    json.load(open(path, encoding="utf-8"))
    print(f"{os.path.basename(path)}: {len(out)} cases, {sum(len(c['files']) for c in out)} files, "
          f"{sum(len(c['answer']['shows']) for c in out)} shows")
