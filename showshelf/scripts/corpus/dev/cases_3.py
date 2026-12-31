from kit import case, clock, seq


@case("band-code-only-no-text")
def _(c):
    d = "ph94-07-09"
    c.audio(d, seq("ph94-07-09d{d}t{t:02}.shn", [9, 8, 3]), codec="shorten", span=(200, 900))
    c.sums(d, "ph94-07-09.md5", "md5")
    c.show(d, "Phish", "1994-07-09", None, None, None, None)


@case("checksum-list-still-has-the-real-names")
def _(c):
    d = "BURN ME 4"
    c.audio(d, seq("Track{t:02}.flac", [8]), span=(250, 800))
    real = [f"rre2005-07-23 Fillmore SF t{i:02} {x}.flac" for i, x in enumerate(
        ["Lordy Lordy", "Elko", "Dandelion Wine", "Mission Man", "Warhead Boogie", "Old Man and the Land", "Been Down This Road",
         "Bringin' My Baby Back Home"], 1)]
    c.sums(d, "ffp.txt", "ffp", names=real)
    c.show(d, "Railroad Earth", "2005-07-23", "The Fillmore", "San Francisco", "CA",
           ["Lordy Lordy", "Elko", "Dandelion Wine", "Mission Man", "Warhead Boogie", "Old Man and the Land",
            "Been Down This Road", "Bringin' My Baby Back Home"])


@case("folder-year-typo-weekday-settles-it")
def _(c):
    d = "biscuits/tdb2013-08-23"
    s = c.text(f"{d}/tdb2003-08-23.txt", """
The Disco Biscuits
Saturday, August 23, 2003
Camp Bisco IV, Hunter Mountain, Hunter NY

Schoeps CMC641 > Beyer MV100 > SBM-1 > M1
Taped by Wendell Oakes

Set 1
1. «Shelby Rose» >
2. «Basis for a Day» >
3. «Mindless Dribble»
4. «Kitchen Mitts»
5. «Spacebirdmatingcall»

Set 2
6. «Helicopters» >
7. «Magellan» >
8. «Helicopters»
9. «Home Again»
10. «I-Man» >
11. «Crickets»
""")
    c.audio(d, seq("tdb2003-08-23t{t:02}.flac", [11]), span=(400, 1500))
    c.show(d, "The Disco Biscuits", "2003-08-23", "Camp Bisco", "Hunter", "NY", s, venueAlso=["Hunter Mountain"])


@case("world-cafe-fm-interview-and-songs")
def _(c):
    d = "Josh Ritter_World Cafe WXPN 2006-04-18"
    s = c.text(f"{d}/JR notes.txt", """
Josh Ritter on "The World Cafe" (WXPN, Philadelphia PA)
broadcast April 18 2006, probably taped a few weeks before

1 intro & talk about Idaho
2 «Girl in the War»
3 talk: the war songs
4 «Thin Blue Flame»
5 talk: writing on tour
6 «Lillian, Egypt»
7 «Good Man»
8 outro

FM (Sangean HDT-1) > Edirol R-09
""", eol="\n")
    c.audio(d, seq("wxpn-{t}.flac", [8]), secs=clock("1:58 4:20 3:33 9:41 4:02 3:10 4:12 0:40"))
    c.show(d, "Josh Ritter", "2006-04-18", "WXPN World Cafe", "Philadelphia", "PA",
           ["Intro", s[0], "Talk", s[1], "Talk", s[2], s[3], "Outro"], venueAlso=["WXPN"])


@case("two-text-files-old-and-retracked")
def _(c):
    d = "Leo Kottke 1981-10-31"
    c.text(f"{d}/kottke81.txt", """
Leo Kottke, 10/31/81, Coffman Union, Minneapolis
1 Vaseline Machine Gun
2 Pamela Brown / Ojo
3 Louise
4 talk
5 Easter / June Bug
6 Eight Miles High
""")
    s = c.text(f"{d}/kottke81_RETRACKED_v2.txt", """
Leo Kottke
Coffman Memorial Union, University of Minnesota, Minneapolis, MN
October 31, 1981

v2 - split the medleys and dropped the 4 minute chat about the alligator (it lives in my heart). Use this list not
the old one!

1 «Vaseline Machine Gun»
2 «Pamela Brown»
3 «Ojo»
4 «Louise»
5 «Easter»
6 «June Bug»
7 «Eight Miles High»
""")
    c.audio(d, seq("lk81-10-31 v2 {t}.flac", [7]), span=(120, 340))
    c.show(d, "Leo Kottke", "1981-10-31", "Coffman Memorial Union", "Minneapolis", "MN", s)


@case("three-sources-and-one-transcode")
def _(c):
    root = "Phish/98.11.02 Salt Lake"
    s = ["Tube", "Drowned", "Jesus Just Left Chicago", "Driver", "Bittersweet Motel", "Limb by Limb", "Wading in the Velvet Sea",
         "Sample in a Jar", "You Enjoy Myself", "Harpua", "Chalk Dust Torture", "Fluffhead"]
    info = """
Phish
Monday November 2, 1998
E Center, West Valley City, UT

{src}

Set 1: Tube, Drowned > Jesus Just Left Chicago, Driver, Bittersweet Motel, Limb by Limb, Wading in the Velvet Sea,
Sample in a Jar
Set 2: You Enjoy Myself, Harpua, Chalk Dust Torture
Encore: Fluffhead
"""
    a, b, x = f"{root}/ph98-11-02 SBD", f"{root}/ph98-11-02 schoeps AUD", f"{root}/ph98-11-02 AKG AUD"
    for d, src, tag in [(a, "Source 1: soundboard, 2nd set has a dropout at the start", "sbd"),
                        (b, "Source 2: Schoeps mk5 > KC5 > M222 > NT222 > DA-P1", "mk5"),
                        (x, "Source 3: AKG 483 > SBM-1 > D8, section 14 row 6", "akg")]:
        c.text(f"{d}/info.txt", info.replace("{src}", src))
        c.audio(d, [f"ph98-11-02{tag}_{t:02}.flac" for t in range(1, 13)], span=(260, 1200))
        c.show(d, "Phish", "1998-11-02", "E Center", "West Valley City", "UT", s)
    m = f"{root}/ph98-11-02 SBD/mp3"
    c.copy(a, m, codec="mp3", ext="mp3", kbps=256)
    c.show(m, "Phish", "1998-11-02", "E Center", "West Valley City", "UT", s, dup=a)


@case("unpadded-numbers")
def _(c):
    d = "Widespread Panic/Red Rocks 6-28-96"
    s = c.audio(d, """
1 «Pickin' Up the Pieces».mp3
2 «Tall Boy».mp3
3 «Wondering».mp3
4 «Papa Johnny Road».mp3
5 «Pleas».mp3
6 «Makes Sense to Me».mp3
7 «Diner».mp3
8 «Barstools and Dreamers».mp3
9 «Space Wrangler».mp3
10 «Hatfield».mp3
11 «Drums».mp3
12 «Red Hot Mama».mp3
13 «Climb to Safety».mp3
""", codec="mp3", kbps=128, artist="Widespread Panic")
    c.show(d, "Widespread Panic", "1996-06-28", "Red Rocks", None, None, s, cityAlso=["Morrison"])


@case("two-cds-dragged-into-one-mac-folder")
def _(c):
    d = "Nickel Creek 2003.03.07 - The Barns at Wolf Trap, Vienna, VA"
    s = c.text(f"{d}/nc.txt", """
NICKEL CREEK
The Barns at Wolf Trap, Vienna, VA
March 7, 2003

cd one: «Ode to a Butterfly» // «Speak» // «The Lighthouse's Tale» // «Smoothie Song» // «Reasons Why» // «Spit on a Stranger»
cd two: «House Carpenter» // «Sweet Afton» // «When You Come Back Down» // «Young» // «The Fox»
""", enc="mac_roman", eol="\r")
    # The Finder renames the second "1 Audio Track.aiff" to "1 Audio Track 2.aiff" when folders are merged.
    c.audio(d, seq("{t} Audio Track.aiff", [6]) + seq("{t} Audio Track 2.aiff", [5]), codec="aiff", span=(170, 420))
    c.show(d, "Nickel Creek", "2003-03-07", "The Barns at Wolf Trap", "Vienna", "VA", s)


@case("monsters-of-rock-donington")
def _(c):
    d = "Iron Maiden - Monsters Of Rock 20.8.88 Donington"
    s = c.audio(d, """
CD1_01_«Moonchild».mp3
CD1_02_«The Evil That Men Do».mp3
CD1_03_«The Prisoner».mp3
CD1_04_«Infinite Dreams».mp3
CD1_05_«The Trooper».mp3
CD1_06_«Can I Play with Madness».mp3
CD1_07_«Heaven Can Wait».mp3
CD2_01_«Wasted Years».mp3
CD2_02_«The Clairvoyant».mp3
CD2_03_«Seventh Son of a Seventh Son».mp3
CD2_04_«The Number of the Beast».mp3
CD2_05_«Hallowed Be Thy Name».mp3
CD2_06_«Iron Maiden».mp3
CD2_07_«Run to the Hills».mp3
CD2_08_«Running Free».mp3
CD2_09_«Sanctuary».mp3
""", codec="mp3", kbps=160, artist="Iron Maiden", other={"GENRE": "Heavy Metal"})
    c.junk(f"{d}/cover_front.jpg", f"{d}/cover_back.jpg", f"{d}/ticket.jpg")
    c.show(d, "Iron Maiden", "1988-08-20", "Donington", "Donington", None, s, venueAlso=["Monsters of Rock", "Donington Park"])


@case("inline-numbered-setlist")
def _(c):
    d = "bsf1998-07-17.shn"
    s = c.text(f"{d}/bsf1998-07-17.txt", """
Blues Traveler guest-heavy night? No - BELA FLECK & THE FLECKTONES
07.17.98 -- Chautauqua Auditorium -- Boulder, CO
DISC 1: 1.«Shocktime» 2.«Almost 12» 3.«Lochs of Dread» 4.«Stomping Grounds» 5.«Big Country» 6.«Victor solo|Victor Wooten Solo»
DISC 2: 1.«Sinister Minister» 2.«Next» 3.«New South Africa» 4.«Throwdown at the Hoedown» 5.«Hoedown» 6.«Blu-bop|Blu-Bop»
AUD (Audio Technica 4051s) > DAT > CDR (TAO, sorry about the 2 second gaps)
""")
    c.audio(d, seq("bsf1998-07-17d{d}t{t:02}.shn", [6, 6]), codec="shorten", span=(280, 700))
    c.show(d, "Béla Fleck and the Flecktones", "1998-07-17", "Chautauqua Auditorium", "Boulder", "CO", s)


@case("medleys-share-a-file")
def _(c):
    d = "MMW 2002-10-19 Tabernacle Atlanta"
    c.text(f"{d}/mmw 2002-10-19.txt", """
Medeski Martin & Wood
Saturday 10/19/02
The Tabernacle, Atlanta, Georgia

t01  Pappy Check > Uninvisible
t02  Your Name Is Snake Anthony
t03  I Wanna Ride You
t04  Bubblehouse > Drums > Bubblehouse
t05  Chubb Sub
t06  Hey-Hee-Hi-Ho > Last Chance to Dance Trance (Perhaps)
t07  Sugar Craft
t08  E: Everyday People

oktavas > ua-5 > jb3 -- Curtis
""")
    s = ["Pappy Check > Uninvisible", "Your Name Is Snake Anthony", "I Wanna Ride You", "Bubblehouse > Drums > Bubblehouse",
         "Chubb Sub", "Hey-Hee-Hi-Ho > Last Chance to Dance Trance (Perhaps)", "Sugar Craft", "Everyday People"]
    c.audio(d, seq("mmw2002-10-19t{t:02}.flac", [8]), secs=clock("14:02 6:33 5:50 17:20 6:01 15:15 7:07 6:20"))
    c.show(d, "Medeski Martin & Wood", "2002-10-19", "The Tabernacle", "Atlanta", "GA", s)


@case("fewer-files-than-songs-no-way-to-tell")
def _(c):
    d = "Clutch 5-27-05"
    c.text(f"{d}/setlist.txt", """
clutch - headliners music hall, louisville ky - 5/27/05

the mob goes wild
cypress grove
pure rock fury
burning beard
promoter (of earthbound causes)
ship of gold
the regulator
profits of doom
one eye $
big news i
big news ii
spacegrass
""", eol="\n")
    c.audio(d, seq("DS_{t:03}.WAV", [8]), codec="wav", span=(200, 700))
    c.show(d, "Clutch", "2005-05-27", "Headliners Music Hall", "Louisville", "KY", None)


@case("newport-jazz-festival-set")
def _(c):
    d = "Dizzy Gillespie Reunion Big Band - Newport Jazz Festival - July 1968"
    s = c.text(f"{d}/dizzy.txt", """
Dizzy Gillespie Reunion Big Band
Newport Jazz Festival, Festival Field, Newport, RI
Friday, July 5, 1968

VOA broadcast tape > reel > DAT > CD-R

1. announcement
2. «Things to Come»
3. «Con Alma»
4. «Lover Come Back to Me»
5. «Manteca»
6. «Emanon»
""")
    c.audio(d, seq("DG-NJF68-{t}.flac", [6]), secs=clock("1:02 5:50 6:41 7:03 9:38 6:15"), ch=1)
    c.show(d, "Dizzy Gillespie Reunion Big Band", "1968-07-05", "Newport Jazz Festival", "Newport", "RI",
           ["Announcement"] + s, venueAlso=["Festival Field"], bandAlso=["Dizzy Gillespie"])


@case("bonnaroo-late-night-after-midnight")
def _(c):
    d = "bonnaroo2008/ghostland-observatory-late-night"
    s = c.text(f"{d}/go2008-06-13.txt", """
Ghostland Observatory
2008-06-13 (late night - actually started 2:30 AM on the 14th, billed as Friday so filed as 6/13)
This Tent
Bonnaroo Music & Arts Festival
Great Stage Park, Manchester, TN

Avantone CK1 > Oade ACM UA5 > iRiver H120 (Rockbox)

01. crowd/laser hum
02. «Piano Man»
03. «The Band Marches On»
04. «Heavy Heart»
05. «Midnight Voyage»
06. «Silver City»
07. «Rich Man»
08. «Vibrate»
09. «Sad Sad City»
""", eol="\n")
    c.audio(d, seq("go2008-06-13t{t:02}.flac", [9]), secs=clock("1:41 4:44 4:50 5:20 5:02 4:12 5:33 6:40 6:15"))
    c.show(d, "Ghostland Observatory", "2008-06-13", "Bonnaroo Music & Arts Festival", "Manchester", "TN",
           ["Crowd"] + s, venueAlso=["Great Stage Park", "This Tent"])


@case("phish-nye-three-cd-folders")
def _(c):
    root = "PHISH NEW YEARS 1995 MSG"
    s = c.text(f"{root}/ph1995-12-31.txt", """
PHISH  12.31.95  MADISON SQUARE GARDEN  NEW YORK, NEW YORK

SBD(?) > DAT(x) > CDR

[CD1] first set
«Punch You in the Eye», «The Sloth», «Reba», «The Squirming Coil», «Maze», «Colonel Forbin's Ascent» ->
«Fly Famous Mockingbird», «Sparkle», «Chalk Dust Torture»
[CD2] second set
«Drowned» -> «The Lizards», «Axilla, Pt. II», «Runaway Jim» -> «Strange Design», «Mike's Song»
[CD3] third set + encore
«Auld Lang Syne» -> «Weekapaug Groove» -> «Sea and Sand», «You Enjoy Myself», «Frankenstein», «Johnny B. Goode»
""")
    f = []
    for n, k in enumerate([9, 6, 6], 1):
        f.append(f"{root}/cd{n}of3")
        c.audio(f[-1], seq("track{t:02}.cdda.wav", [k]), codec="wav", span=(180, 1000))
    c.show(f, "Phish", "1995-12-31", "Madison Square Garden", "New York", "NY", s)


@case("sets-as-single-wav-files")
def _(c):
    d = "MASTERS/2016-03-12 Leftover Hank at the Buttermilk Grange"
    c.text(f"{d}/setlist photo typed up.txt", """
Leftover Hank
Buttermilk Grange Hall, Nelsonville, Ohio
Saturday 3/12/16
raw 24/48 off the R-05, never tracked. one file per set.

Set 1
Hey Good Lookin'
Rank Stranger
Little Georgia Rose
Cuckoo Bird
Set 2
Lost Highway
Angel Band
Settin' the Woods on Fire
I Saw the Light
""", eol="\n")
    s = ["Hey Good Lookin'", "Rank Stranger", "Little Georgia Rose", "Cuckoo Bird", "Lost Highway", "Angel Band",
         "Settin' the Woods on Fire", "I Saw the Light"]
    c.audio(d, ["R05_0031 set 1.WAV", "R05_0032 set 2.WAV"], codec="wav", rate=48000, bits=24, secs=[1120, 1304])
    c.show(d, "Leftover Hank", "2016-03-12", "Buttermilk Grange Hall", "Nelsonville", "OH", s, check=False)


@case("japanese-titled-zeppelin-bootleg")
def _(c):
    d = "LED ZEPPELIN - THE PURPLE BLIMP"
    s = c.text(f"{d}/ledzep.txt", """
LED ZEPPELIN  "THE PURPLE BLIMP"  (3CD)
Silver discs, no label name on the spine

Live at the Inglewood Forum, Los Angeles, CA, USA  23rd June 1977
Audience recording (excellent stereo, cut in No Quarter fixed from 2nd source)

DISC 1
1.«The Song Remains the Same» 2.«Sick Again» 3.«Nobody's Fault But Mine» 4.«Over the Hills and Far Away»
5.«Since I've Been Loving You» 6.«No Quarter»
DISC 2
1.«Ten Years Gone» 2.«The Battle of Evermore» 3.«Going to California» 4.«Black Country Woman» 5.«Bron-Y-Aur Stomp»
6.«White Summer / Black Mountain Side» 7.«Kashmir»
DISC 3
1.«Trampled Under Foot» 2.«Out on the Tiles / Moby Dick» 3.«Guitar Solo» 4.«Achilles Last Stand» 5.«Stairway to Heaven»
6.«Whole Lotta Love» 7.«Rock and Roll»
""")
    c.audio(d, seq("LZ PB D{d} T{t}.flac", [6, 7, 7]), span=(180, 1300))
    c.show(d, "Led Zeppelin", "1977-06-23", "Inglewood Forum", "Los Angeles", "CA", s, venueAlso=["The Forum", "LA Forum"],
           cityAlso=["Inglewood"])


@case("floyd-vinyl-rip-dsd")
def _(c):
    d = "Pink Floyd - Animal Instincts (vinyl) DSF"
    s = c.audio(d, """
A1. «Sheep».dsf
A2. «Pigs on the Wing (Part 1)».dsf
B1. «Dogs».dsf
C1. «Pigs on the Wing (Part 2)».dsf
C2. «Pigs (Three Different Ones)».dsf
D1. «Careful with That Axe, Eugene».dsf
""", codec="dsd", rate=2822400, bits=1, span=(90, 1100), artist="Pink Floyd", album="Animal Instincts",
        comment="Oakland Coliseum, Oakland, California, May 9 1977. 2LP, my copy is number 212")
    c.show(d, "Pink Floyd", "1977-05-09", "Oakland Coliseum", "Oakland", "CA", s)


@case("cyrillic-kino-cp1251")
def _(c):
    d = "Кино - Лужники 1990"
    s = c.text(f"{d}/список.txt", """
КИНО
Большая спортивная арена "Лужники", Москва
24 июня 1990 г.

01. «Группа крови»
02. «Закрой за мной дверь, я ухожу»
03. «Мама, мы все тяжело больны»
04. «Последний герой»
05. «Пачка сигарет»
06. «Перемен»
07. «Звезда по имени Солнце»
08. «Спокойная ночь»

запись с пульта
""", enc="cp1251")
    c.audio(d, seq("kino_{t:02}.mp3", [8]), codec="mp3", kbps=192)
    c.show(d, "Кино", "1990-06-24", "Лужники", "Москва", "Россия", s, bandAlso=["Kino"], venueAlso=["Luzhniki"],
           cityAlso=["Moscow"], regionAlso=["Russia"])


@case("polish-cp1250")
def _(c):
    d = "Stańko Quartet 2004 Wrocław"
    s = c.text(f"{d}/opis.txt", """
Tomasz Stańko Quartet
Jazz nad Odrą, Wrocław, 23.04.2004
Tomasz Stańko - trąbka, Marcin Wasilewski - fortepian, Sławomir Kurkiewicz - kontrabas, Michał Miśkiewicz - perkusja

1. «Suspended Variations»
2. «Terminal 7»
3. «Little Thing Jesus»
4. «Sleep Safe and Warm»
5. «Euforia»

nagranie radiowe, Polskie Radio Program 2
""", enc="cp1250")
    c.audio(d, seq("stanko{t}.ape", [5]), codec="ape", span=(400, 1100))
    c.show(d, "Tomasz Stańko Quartet", "2004-04-23", "Jazz nad Odrą", "Wrocław", "Poland", s)


@case("australia-state-codes")
def _(c):
    d = "Dirty Three - Corner Hotel, Richmond VIC - 14 Mar 2012"
    s = c.audio(d, """
01 «Rain Song».flac
02 «Furnace Skies».flac
03 «Some Summers They Drop Like Flys|Some Summers They Drop Like Flies».flac
04 «The Restless Waves».flac
05 «Everything's Fucked».flac
06 «Sue's Last Ride».flac
07 «Deep Waters».flac
""", artist="Dirty Three", span=(300, 800))
    c.show(d, "Dirty Three", "2012-03-14", "Corner Hotel", "Richmond", "VIC", s, cityAlso=["Melbourne"])


@case("tragically-hip-canada")
def _(c):
    d = "The Tragically Hip 1995-02-10 Winnipeg Arena"
    s = c.text(f"{d}/hip95.txt", """
The Tragically Hip
Winnipeg Arena
Winnipeg, Manitoba, Canada
Fri Feb 10/95

(aud) D7 master, Sony ECM-MS957

1. «Grace, Too»
2. «Fully Completely»
3. «Courage (for Hugh MacLennan)»
4. «Daredevil»
5. «Greasy Jungle»
6. «Nautical Disaster»
7. «At the Hundredth Meridian»
8. «So Hard Done By»
9. «New Orleans Is Sinking»
10. «Locked in the Trunk of a Car»
11. «Scared»
12. «Little Bones»
""")
    c.audio(d, seq("hip95-02-10-{t:02}.shn", [12]), codec="shorten")
    c.show(d, "The Tragically Hip", "1995-02-10", "Winnipeg Arena", "Winnipeg", "MB", s)


@case("amoeba-in-store")
def _(c):
    d = "M. Ward @ Amoeba Hollywood (instore) 2-18-2009"
    s = c.audio(d, """
01 «For Beginners».m4a
02 «Never Had Nobody Like You».m4a
03 «Hold Time».m4a
04 «Rave On».m4a
05 «Epistemology».m4a
06 «Chinese Translation».m4a
""", codec="aac", artist="M. Ward", album="Amoeba In-Store 2009-02-18", track=True, span=(130, 300))
    c.show(d, "M. Ward", "2009-02-18", "Amoeba", "Hollywood", None, s, venueAlso=["Amoeba Music", "Amoeba Hollywood"])


@case("tv-taping-from-dvd-audio")
def _(c):
    d = "Wilco ACL 1999"
    s = c.text(f"{d}/acl.txt", """
WILCO - Austin City Limits taping
Studio 6A, KLRU, Austin, TX
taped Nov. 2 1999 / this is the full taping not just the half hour that aired

dvd > vob > ac3 > wav 48k > flac

1 «A Shot in the Arm»
2 «Red-Eyed and Blue»
3 «I Got You (At the End of the Century)»
4 «Via Chicago»
5 «Hotel Arizona»
6 «How to Fight Loneliness»
7 «Misunderstood»
8 «Passenger Side»
""")
    c.audio(d, seq("acl_title01_chapter{t:02}.flac", [8]), rate=48000, span=(160, 420))
    c.show(d, "Wilco", "1999-11-02", "Studio 6A", "Austin", "TX", s, venueAlso=["Austin City Limits", "KLRU Studio 6A"])


@case("rehearsal-with-takes")
def _(c):
    d = "gd1977-02-XX rehearsals"
    s = c.text(f"{d}/about.txt", """
Grateful Dead
rehearsals, Club Front, San Rafael, CA
February 1977, exact day not known

01 «Terrapin Station» (instrumental, take 1)
02 «Terrapin Station» (instrumental, take 2)
03 «Estimated Prophet» (breakdown)
04 «Estimated Prophet»
05 «Fire on the Mountain» (Mickey rap)
""")
    c.audio(d, seq("reh{t:02}.flac", [5]))
    c.show(d, "Grateful Dead", None, "Club Front", "San Rafael", "CA", s, partialDate="1977-02")


@case("banter-and-tuning-have-their-own-tracks")
def _(c):
    d = "ds2012-07-14.gefell.flac16"
    s = c.text(f"{d}/ds2012-07-14.txt", """
Dawes
07/14/2012
The Pageant
St. Louis, MO

Microtech Gefell M210 > Lunatec V2 > Benchmark AD2K+ > SD 702
Transfer: Reaper > flac

01 intro
02 «The Way You Laugh»
03 «If I Wanted Someone»
04 banter
05 «When My Time Comes»
06 «Fire Away»
07 «A Little Bit of Everything»
08 tuning
09 «Million Dollar Bill»
10 «Peace in the Valley»
11 encore break
12 «Time Spent in Los Angeles»
""", eol="\n")
    c.audio(d, seq("ds2012-07-14t{t:02}.flac", [12]), secs=clock("0:55 4:40 5:12 1:20 5:50 6:20 6:01 0:49 4:52 8:30 2:12 5:00"))
    c.show(d, "Dawes", "2012-07-14", "The Pageant", "St. Louis", "MO",
           ["Intro", *s[:2], "Banter", *s[2:5], "Tuning", *s[5:7], "Encore Break", s[7]])


@case("folder-tree-by-venue")
def _(c):
    root = "9-30 Club/"
    for sub, band, day, names in [
        ("Son Volt 10-17-95", "Son Volt", "1995-10-17", """
01-«Route».flac
02-«Loose String».flac
03-«Live Free».flac
04-«Tear Stained Eye».flac
05-«Windfall».flac
06-«Drown».flac
07-«Mystifies Me».flac"""),
        ("Whiskeytown 9-12-97", "Whiskeytown", "1997-09-12", """
01-«16 Days».flac
02-«Yesterday's News».flac
03-«Dancing with the Women at the Bar».flac
04-«Houses on the Hill».flac
05-«Excuse Me While I Break My Own Heart Tonight».flac
06-«Not Home Anymore».flac"""),
        ("Old 97's 6-4-99", "Old 97's", "1999-06-04", """
01-«Barrier Reef».flac
02-«Murder (Or a Heart Attack)».flac
03-«Jagged».flac
04-«Doreen».flac
05-«Big Brown Eyes».flac
06-«Timebomb».flac""")]:
        d = root + sub
        s = c.audio(d, names, span=(140, 380))
        c.show(d, band, day, "9:30 Club", None, None, s, cityAlso=["Washington"])


@case("festival-set-on-year-shelf")
def _(c):
    d = "1994/08 Aug/14 - Woodstock 94 - Primus"
    s = c.text(f"{d}/primus-woodstock.txt", """
PRIMUS
Woodstock '94, North Stage
Winston Farm, Saugerties, New York
8.14.94 (Sunday)

PPV audio > hi-fi VHS > DAT > CD

«Those Damned Blue-Collar Tweekers»
«Pudding Time»
«Jerry Was a Race Car Driver»
«Bob»
«Is It Luck?»
«Here Come the Bastards»
«My Name Is Mud»
«Tommy the Cat»
""")
    c.audio(d, seq("WS94-PRIMUS-{t:02}.mp3", [8]), codec="mp3", kbps=192)
    c.show(d, "Primus", "1994-08-14", "Woodstock '94", "Saugerties", "NY", s, venueAlso=["Winston Farm"])


@case("sbd-shn-and-flac-conversion")
def _(c):
    a, b = "gd/gd1969-02-22.sbd.shnf", "gd/gd1969-02-22 (converted)"
    s = c.text(f"{a}/gd69-02-22.txt", """
Grateful Dead
Dream Bowl
Vallejo, CA
2/22/69

MR > DAT > CDR

1 «Dark Star» >
2 «Doin' That Rag»
3 «St. Stephen» >
4 «The Eleven» >
5 «Turn On Your Lovelight»
6 «Death Don't Have No Mercy» >
7 «Cosmic Charlie»
""")
    c.audio(a, seq("gd69-02-22t{t:02}.shn", [7]), codec="shorten", span=(300, 1300))
    c.sums(a, "gd69-02-22.st5", "st5")
    c.copy(a, b, codec="flac", ext="flac", title=s, artist="Grateful Dead", album="1969-02-22 Dream Bowl, Vallejo, CA", track=True)
    v = ("Grateful Dead", "1969-02-22", "Dream Bowl", "Vallejo", "CA")
    c.show(a, *v, s)
    c.show(b, *v, s, dup=a, dupEither=True)


@case("typed-in-caps-with-band-in-the-middle")
def _(c):
    d = "ALEJANDRO_CAMBRIDGE"
    s = c.text(f"{d}/ALEJANDR.TXT", """
RECORDED BY: "THE HERON"        QUALITY: 9/10
WHERE: HOUSE OF BLUES, CAMBRIDGE MA
WHO: ALEJANDRO ESCOVEDO ORCHESTRA
WHEN: MARCH 23RD 1999
HOW: NAK CP-1 -> D6C -> CDR

TRACK 1: «PARADISE|Paradise»
TRACK 2: «BABY'S GOT NEW PLANS|Baby's Got New Plans»
TRACK 3: «LAST TO KNOW|Last to Know»
TRACK 4: «GRAVITY/FALLING DOWN AGAIN|Gravity/Falling Down Again»
TRACK 5: «PISSED OFF 2 AM|Pissed Off 2 AM»
TRACK 6: «THIRTEEN YEARS|Thirteen Years»
TRACK 7: «CASTANETS|Castanets»
""", enc="ascii")
    c.audio(d, seq("TRK{t:02}.WAV", [7]), codec="wav")
    c.show(d, "Alejandro Escovedo", "1999-03-23", "House of Blues", "Cambridge", "MA", s,
           bandAlso=["Alejandro Escovedo Orchestra"])


@case("neutral-milk-hotel-wrong-year-in-tags")
def _(c):
    d = "Neutral Milk Hotel - Uptown Lounge Athens GA 1997-05-10"
    s = c.audio(d, """
01 «The King of Carrot Flowers, Pt. One».mp3
02 «The King of Carrot Flowers, Pts. Two & Three».mp3
03 «In the Aeroplane Over the Sea».mp3
04 «Two-Headed Boy».mp3
05 «The Fool».mp3
06 «Holland, 1945».mp3
07 «Oh Comely».mp3
08 «Ghost».mp3
09 «Naomi».mp3
10 «Engine».mp3
""", codec="mp3", kbps=192, artist="Neutral Milk Hotel", album="Live", date="2007", track=True, other={"GENRE": "Indie"})
    c.show(d, "Neutral Milk Hotel", "1997-05-10", "Uptown Lounge", "Athens", "GA", s)


@case("ralph-stanley-plain")
def _(c):
    d = "Ralph Stanley - Smith's Olde Bar - Atlanta"
    s = c.text(f"{d}/ralph.txt", """
Dr. Ralph Stanley & the Clinch Mountain Boys
Smith's Olde Bar, Atlanta GA
2-7-2002

rail mount, rode mt5 > ad2k > d7

1 instrumental > «How Mountain Girls Can Love»
2 «Pretty Polly»
3 «Man of Constant Sorrow»
4 «Little Maggie»
5 «Rank Strangers»
6 «O Death»
7 «Clinch Mountain Backstep»
8 «Angel Band»
""")
    c.audio(d, seq("ralph {t} of 8.flac", [8]), span=(140, 330))
    c.show(d, "Ralph Stanley & the Clinch Mountain Boys", "2002-02-07", "Smith's Olde Bar", "Atlanta", "GA", s,
           bandAlso=["Ralph Stanley"])


@case("big5-taiwan-festival")
def _(c):
    d = "Mogwai Taipei"
    s = c.text(f"{d}/說明.txt", """
Mogwai 台北現場
The Wall 公館
2006年11月20日

01 «Yes! I Am a Long Way from Home»
02 «Friend of the Night»
03 «Travel Is Dangerous»
04 «Hunted by a Freak»
05 «Ithica 27-9»
06 «Mogwai Fear Satan»

自己錄的,請勿販售
""", enc="big5")
    c.audio(d, seq("mog-tpe-{t}.m4a", [6]), codec="alac", span=(300, 960))
    c.show(d, "Mogwai", "2006-11-20", "The Wall", "Taipei", "Taiwan", s)


@case("empty-text-files-good-tags")
def _(c):
    d = "Lettuce_2018-07-28_Portsmouth-RI"
    t = ["Trillogy", "Phyllis", "The Force", "Lude Pt. 2", "Sounds Like a Party", "Mt. Crushmore", "Madison Square", "Squadlive"]
    c.audio(d, seq("lettuce180728_{t:02}.flac", [8]), rate=48000, bits=24, title=t, artist="Lettuce", track=True,
            album="Lettuce Live at Levitate Backyard", date="2018-07-28", venue="Levitate Backyard", location="Portsmouth, RI",
            other={"SOURCE": "SBD"}, span=(300, 900))
    c.text(f"{d}/info.txt", "", raw=True)
    c.show(d, "Lettuce", "2018-07-28", "Levitate Backyard", "Portsmouth", "RI", t)


@case("titles-missing-on-some-files")
def _(c):
    d = "Dr. Dog 2010-04-22 Bluebird"
    c.audio(d, seq("DR0000_{t:04}.mp3", [9]), codec="mp3", kbps=320, artist="Dr. Dog",
            album="Bluebird Nightclub, Bloomington, IN 4/22/10", track=True,
            title=["Shadow People", "Stranger", None, "The Breeze", None, "Heart It Races", "The Rabbit, the Bat & the Reindeer",
                   None, "Jackie Wants a Black Eye"])
    c.show(d, "Dr. Dog", "2010-04-22", "Bluebird Nightclub", "Bloomington", "IN",
           ["Shadow People", "Stranger", None, "The Breeze", None, "Heart It Races", "The Rabbit, the Bat & the Reindeer",
            None, "Jackie Wants a Black Eye"])


@case("unknown-band-open-mic")
def _(c):
    d = "recordings/open mic/zoom0004"
    c.audio(d, ["ZOOM0004.WAV", "ZOOM0005.WAV", "ZOOM0006.WAV"], codec="wav", rate=48000, bits=24, span=(180, 900))
    c.text(f"{d}/who.txt", "guy with the red hat - 3 songs, second one is his. he said look him up but i lost the napkin\n"
                           "the anchor, oct 9", eol="\n")
    c.show(d, None, None, "The Anchor", None, None, None)
