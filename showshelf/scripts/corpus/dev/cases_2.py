from kit import case, clock, seq


@case("day-first-numeric-settled-by-text")
def _(c):
    d = "REM 05-06-95 Milton Keynes"
    c.text(f"{d}/rem-mk.txt", """
R.E.M.
Milton Keynes National Bowl, England
Monday, 5th June 1995
(support: Radiohead, the Cranberries)

AUD, Sony WM-D6C, 1st gen TDK SA90 x2 -> CDR -> FLAC

Side A
 What's the Frequency, Kenneth?
 Circus Envy
 Crush with Eyeliner
 Drive
 Turn You Inside-Out
 Try Not to Breathe
 I Took Your Name
Side B
 Undertow
 Bang and Blame
 I Don't Sleep, I Dream
 Strange Currencies
 Man on the Moon
 Country Feedback
 Losing My Religion
""")
    s = ["What's the Frequency, Kenneth?", "Circus Envy", "Crush with Eyeliner", "Drive", "Turn You Inside-Out",
         "Try Not to Breathe", "I Took Your Name", "Undertow", "Bang and Blame", "I Don't Sleep, I Dream",
         "Strange Currencies", "Man on the Moon", "Country Feedback", "Losing My Religion"]
    c.audio(d, seq("{t:02}.flac", [14]))
    c.show(d, "R.E.M.", "1995-06-05", "National Bowl", "Milton Keynes", "England", s)


@case("ambiguous-numeric-date-stays-unknown")
def _(c):
    d = "The Cure 05.07.92"
    s = c.audio(d, """
01 «Open».mp3
02 «High».mp3
03 «Pictures of You».mp3
04 «Lullaby».mp3
05 «Just Like Heaven».mp3
06 «Fascination Street».mp3
07 «A Night Like This».mp3
08 «Trust».mp3
09 «Doing the Unstuck».mp3
10 «Friday I'm in Love».mp3
11 «In Between Days».mp3
12 «From the Edge of the Deep Green Sea».mp3
13 «Never Enough».mp3
14 «Cut».mp3
15 «End».mp3
""", codec="mp3", kbps=160)
    # May 7 or 5 July: nothing in the folder says which.
    c.show(d, "The Cure", None, None, None, None, s, partialDate="1992")


@case("yymmdd-japanese-label")
def _(c):
    d = "KEITH JARRETT TRIO 960330 TOKYO"
    s = c.text(f"{d}/メモ.txt", """
キース・ジャレット・トリオ
1996年3月30日(土) 東京・オーチャードホール
Keith Jarrett (p) Gary Peacock (b) Jack DeJohnette (ds)

[1st]
1 «It Could Happen to You»
2 «Never Let Me Go»
3 «Billie's Bounce»
4 «Summer Night»
[2nd]
5 «I'll Remember April»
6 «Mona Lisa»
7 «Autumn Leaves»
[Encore]
8 «Last Night When We Were Young ~ Caribbean Sky|Last Night When We Were Young / Caribbean Sky»
9 «My Funny Valentine»

録音: 客席 DAT
""", enc="utf-8", eol="\n")
    c.audio(d, seq("960330_{t:02}.flac", [9]), span=(300, 900))
    c.show(d, "Keith Jarrett Trio", "1996-03-30", "Orchard Hall", "Tokyo", "Japan", s)


@case("compact-date-no-separators")
def _(c):
    d = "mmj20080620"
    s = c.text(f"{d}/mmj20080620.txt", """
My Morning Jacket
Radio City Music Hall
New York City
June 20, 2008

Neumann skm184 > SD722 (24/48) > Wavelab 6 > r8brain > flac16

01-«Evil Urges»
02-«Off the Record»
03-«What a Wonderful Man»
04-«The Way That He Sings»
05-«I'm Amazed»
06-«Gideon»
07-«Golden»
08-«Lay Low»
09-«Thank You Too!»
10-«Touch Me I'm Going to Scream Pt. 2»
11-«Dondante»
12-«Smokin from Shootin»
13-«Run Thru»
14-«Mahgeetah»
15-«One Big Holiday»
""", eol="\n")
    c.audio(d, seq("mmj20080620t{t:02}.flac", [15]))
    c.sums(d, "mmj20080620.ffp")
    c.sums(d, "mmj20080620.md5", "md5")
    c.show(d, "My Morning Jacket", "2008-06-20", "Radio City Music Hall", "New York", "NY", s)


@case("ddMMMyy-tape-label")
def _(c):
    d = "TAPES/LOS LOBOS 8MAR94 GREAT AMERICAN S.F."
    s = c.audio(d, """
A1 «The Neighborhood».mp3
A2 «Dream in Blue».mp3
A3 «Angels with Dirty Faces».mp3
A4 «Kiko and the Lavender Moon».mp3
A5 «Saint Behind the Glass».mp3
B1 «Don't Worry Baby».mp3
B2 «Volver, Volver».mp3
B3 «Anselma».mp3
B4 «Will the Wolf Survive».mp3
B5 «Bertha».mp3
""", codec="mp3", kbps=192)
    c.show(d, "Los Lobos", "1994-03-08", "Great American Music Hall", "San Francisco", "CA", s)


@case("french-text-latin1")
def _(c):
    d = "Noir Désir - Lyon 96"
    s = c.text(f"{d}/lisez-moi.txt", """
NOIR DÉSIR
Le Transbordeur, Villeurbanne (Lyon)
mercredi 11 décembre 1996

Enregistrement public, micro Sony ECM-909 + MiniDisc
Très bon son, un peu de saturation sur les deux premiers morceaux

CD1
1 - «Fin de siècle»
2 - «Un jour en France»
3 - «À ton étoile»
4 - «Here It Comes Slowly»
5 - «Comme elle vient»
6 - «Tostaky»
7 - «One Trip/One Noise»
8 - «Lazy»

CD2
1 - «L'homme pressé»
2 - «Septembre, en attendant»
3 - «Les persiennes»
4 - «Marlène»
5 - «Les écorchés»
6 - «Aux sombres héros de l'amer»

Merci de ne pas vendre cet enregistrement !
""", enc="latin-1")
    c.audio(d, seq("cd{d}-{t:02}.mp3", [8, 6]), codec="mp3", kbps=192)
    c.show(d, "Noir Désir", "1996-12-11", "Le Transbordeur", "Villeurbanne", "France", s, cityAlso=["Lyon"])


@case("spanish-soda-stereo")
def _(c):
    d = "Soda Stereo - Teatro Gran Rex, Buenos Aires (22-06-1995)"
    s = c.audio(d, """
01. «Ella usó mi cabeza como un revólver».mp3
02. «Disco eterno».mp3
03. «Toma la ruta».mp3
04. «Hombre al agua».mp3
05. «En la ciudad de la furia».mp3
06. «Zoom».mp3
07. «Paseando por Roma».mp3
08. «Planeador».mp3
09. «Ángel eléctrico».mp3
10. «De música ligera».mp3
""", codec="mp3", kbps=128, artist="Soda Stereo", album="Gran Rex 1995", track=True, date="1995")
    c.show(d, "Soda Stereo", "1995-06-22", "Teatro Gran Rex", "Buenos Aires", "Argentina", s)


@case("sigur-ros-mac-roman")
def _(c):
    d = "sigur ros 2002-12-12 reykjavik"
    s = c.text(f"{d}/lestu mig.txt", """
Sigur Rós
Háskólabíó, Reykjavík, Ísland
12. desember 2002

ATH: upptaka úr sal, röð 12

1. «Vaka»
2. «Ný batterí»
3. «Fyrsta»
4. «Samskeyti»
5. «Svefn-g-englar»
6. «Olsen Olsen»
7. «E-bow»
8. «Dauðalagið»
9. «Popplagið»
""", enc="mac_iceland", eol="\r")
    c.audio(d, seq("sr-haskolabio-{t:02}.aif", [9]), codec="aiff", span=(330, 800))
    c.show(d, "Sigur Rós", "2002-12-12", "Háskólabíó", "Reykjavík", "Iceland", s)


@case("italian-springsteen-san-siro")
def _(c):
    d = "BOSS_MILANO_85"
    s = c.text(f"{d}/scaletta.txt", """
Bruce Springsteen & the E Street Band
Stadio San Siro, Milano - venerdì 21 giugno 1985
registrazione dal pubblico (tribuna), nastro di 2a generazione

primo tempo:
«Born in the U.S.A.»
«Badlands»
«Out in the Street»
«Johnny 99»
«Atlantic City»
«The River»
«Working on the Highway»
«Trapped»
«Prove It All Night»
«Glory Days»
«The Promised Land»
«My Hometown»
«Thunder Road»
secondo tempo:
«Cover Me»
«Dancing in the Dark»
«Hungry Heart»
«Cadillac Ranch»
«Downbound Train»
«I'm on Fire»
«Pink Cadillac»
«Bobby Jean»
«Racing in the Street»
bis:
«Rosalita (Come Out Tonight)»
«Jungleland»
«Born to Run»
""", enc="cp1252")
    c.audio(f"{d}/1", seq("{n:02}.shn", [13]), codec="shorten")
    c.audio(f"{d}/2", seq("{n:02}.shn", [9]), codec="shorten")
    c.audio(f"{d}/3", seq("{n:02}.shn", [3]), codec="shorten", span=(400, 700))
    c.show([f"{d}/1", f"{d}/2", f"{d}/3"], "Bruce Springsteen", "1985-06-21", "Stadio San Siro", "Milan", "Italy", s)


@case("dutch-paradiso-low")
def _(c):
    d = "Low (Paradiso kleine zaal, Amsterdam, zo 11 feb 2001)"
    s = c.audio(d, """
low paradiso 01 «Sunflower».ogg
low paradiso 02 «Whitetail».ogg
low paradiso 03 «Dinosaur Act».ogg
low paradiso 04 «Medicine Magazines».ogg
low paradiso 05 «Laser Beam».ogg
low paradiso 06 «July».ogg
low paradiso 07 «Over the Ocean».ogg
low paradiso 08 «Closer».ogg
low paradiso 09 «Will the Night».ogg
low paradiso 10 «Two-Step».ogg
""", codec="vorbis")
    c.show(d, "Low", "2001-02-11", "Paradiso", "Amsterdam", "Netherlands", s)


@case("disc-of-three-separate-top-folders")
def _(c):
    s = ["Feel Like a Stranger", "It Must Have Been the Roses", "On the Road Again", "Brown-Eyed Women", "Hell in a Bucket",
         "Bird Song", "Promised Land"], ["Help on the Way", "Slipknot!", "Franklin's Tower", "Estimated Prophet",
         "Eyes of the World"], ["Drums", "Space", "The Other One", "Stella Blue", "Throwing Stones",
         "Turn On Your Love Light", "The Mighty Quinn"]
    f = []
    for n, x in enumerate(s, 1):
        d = f"Grateful Dead - 1990-07-06 Cardinal Stadium, Louisville KY (Disc {n} of 3)"
        f.append(d)
        c.audio(d, [f"{i:02} {t}.flac" for i, t in enumerate(x, 1)], title=x, artist="Grateful Dead", track=True, disc=n,
                album=f"1990-07-06 Cardinal Stadium, Louisville KY (Disc {n} of 3)")
    c.show(f, "Grateful Dead", "1990-07-06", "Cardinal Stadium", "Louisville", "KY", sum(s, []))


@case("id3v1-cut-off-titles")
def _(c):
    d = "mp3/Tori Amos"
    full = ["Beauty Queen / Horses", "Leather", "Cornflake Girl", "Little Earthquakes", "Doughnut Song", "Precious Things",
            "Caught a Lite Sneeze", "Me and a Gun", "Silent All These Years", "Putting the Damage On", "Hey Jupiter",
            "Somewhere Over the Rainbow", "Pretty Good Year"]
    c.audio(d, [f"toriamos-960713-{i:02}.mp3" for i in range(1, 14)], codec="mp3", kbps=128, delay=False,
            title=[x[:30] for x in full], artist="Tori Amos", album="1996-07-13 Paramount Theatre D"[:30], date="1996",
            comment="live - denver", track=True)
    c.show(d, "Tori Amos", "1996-07-13", "Paramount Theatre", "Denver", None, full)


@case("tags-pasted-from-previous-night")
def _(c):
    d = "trey2002-06-08"
    s = c.text(f"{d}/trey2002-06-08.txt", """
Trey Anastasio Band
June 8, 2002
Verizon Wireless Amphitheater, Charlotte, NC

Source: B&K 4011 > Grace V2 > AD1000 > D100

1: «Mr. Completely»
2: «Every Story Ends in Stone»
3: «Burlap Sack and Pumps»
4: «Alive Again»
5: «Money, Love and Change»
6: «Night Speaks to a Woman»

7: «Cayman Review»
8: «Last Tube»
9: «Drifting»
10: «Push On 'Til the Day»
11: «First Tube»

Known problem: my batch tagger left the tags from the 6/6 Atlanta show on these. Song names below are the right ones,
ignore what your player says. I'm not re-uploading.
""")
    wrong = ["Push On 'Til the Day", "Quantegy", "Cayman Review", "Ray Dawn Balloon", "Gotta Jibboo", "Last Tube",
             "Alive Again", "Drifting", "Sand", "At the Gazebo", "First Tube"]
    c.audio(d, seq("trey2002-06-08t{t:02}.flac", [11]), title=wrong, artist="Trey Anastasio", track=True,
            album="2002-06-06 Chastain Park Amphitheatre, Atlanta, GA", span=(300, 1300))
    c.show(d, "Trey Anastasio Band", "2002-06-08", "Verizon Wireless Amphitheater", "Charlotte", "NC", s)


@case("gracenote-matched-the-wrong-album")
def _(c):
    d = "String Bands/hot rize 1987-02-13 telluride CO sheridan opera house"
    s = c.text(f"{d}/tracks.txt", """
1 «Blue Night»
2 «High on a Mountain»
3 «Colleen Malone»
4 «Nellie Kane»
5 «Radio Boogie»
6 «Just Like You»
7 «Walk the Way the Wind Blows»
8 «Untold Stories»
9 «Ninety Nine Years (And One Dark Day)»
""", eol="\n")
    bad = ["Overture", "Allegro con brio", "Andante", "Menuetto", "Finale: Presto", "Adagio", "Rondo", "Scherzo", "Coda"]
    c.audio(d, [f"{i:02} {x.replace(':', '_')}.mp3" for i, x in enumerate(bad, 1)], codec="mp3", title=bad,
            artist="Various Artists", album="Classical Masterpieces, Vol. 4", track=True, other={"GENRE": "Classical"},
            span=(140, 300))
    c.show(d, "Hot Rize", "1987-02-13", "Sheridan Opera House", "Telluride", "CO", s)


@case("files-sorted-by-title-tags-hold-the-order")
def _(c):
    d = "Built to Spill/2009-10-02 The Crocodile, Seattle, WA"
    t = {"Car": 4, "Carry the Zero": 11, "Conventional Wisdom": 7, "Distopian Dream Girl": 6, "Else": 9,
         "Goin' Against Your Mind": 1, "Hindsight": 3, "In the Morning": 2, "Life's a Dream": 8, "Randy Described Eternity": 12,
         "Strange": 5, "The Plan": 10}
    c.audio(d, [f"{x}.m4a" for x in t], codec="aac", title=list(t), track=list(t.values()), artist="Built to Spill",
            albumArtist="Built to Spill", album="2009-10-02 The Crocodile, Seattle, WA", date="2009-10-02")
    c.show(d, "Built to Spill", "2009-10-02", "The Crocodile", "Seattle", "WA", sorted(t, key=t.get))


@case("nfo-with-ascii-box-art")
def _(c):
    d = "Nirvana.1991-11-26.Bremen.DE.AUD-GRUNGETAPES"
    s = c.text(f"{d}/grunge.nfo", """
   ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
   █                G R U N G E                █
   █                 T A P E S                 █
   ▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀
 ║ Artist....: Nirvana                         ║
 ║ Date......: 26/11/1991                      ║
 ║ Place.....: Schlachthof, Bremen, Germany    ║
 ║ Source....: AUD(2) cassette                 ║
 ║ Encoder...: LAME 3.90.3 --alt-preset std    ║
 ╠═════════════════════════════════════════════╣
 ║ 01 «Aneurysm»                          4:36   ║
 ║ 02 «Drain You»                         3:47   ║
 ║ 03 «School»                            2:39   ║
 ║ 04 «Floyd the Barber»                  2:22   ║
 ║ 05 «Smells Like Teen Spirit»           4:52   ║
 ║ 06 «About a Girl»                      2:49   ║
 ║ 07 «Polly»                             3:01   ║
 ║ 08 «Breed»                             3:02   ║
 ║ 09 «Sliver»                            2:07   ║
 ║ 10 «Lithium»                           4:24   ║
 ║ 11 «Territorial Pissings»              2:55   ║
 ╚═════════════════════════════════════════════╝
        greets to everybody still trading tapes
""", enc="cp437")
    c.audio(d, seq("{t:02}-nirvana-bremen91.mp3", [11]), codec="mp3",
            secs=clock("4:36 3:47 2:39 2:22 4:52 2:49 3:01 3:02 2:07 4:24 2:55"))
    c.show(d, "Nirvana", "1991-11-26", "Schlachthof", "Bremen", "Germany", s)


@case("rtf-setlist-from-textedit")
def _(c):
    d = "Leftover Salmon Boulder Theater 12-31-98"
    s = c.text(f"{d}/Leftover setlist.rtf", r"""
{\rtf1\ansi\ansicpg1252\cocoartf102
{\fonttbl\f0\fswiss\fcharset77 Helvetica;\f1\fswiss\fcharset77 Helvetica-Bold;}
{\colortbl;\red255\green255\blue255;}
\margl1440\margr1440\vieww9000\viewh9000\viewkind0
\pard\tx720\ql\qnatural
\f1\b\fs28 \cf0 Leftover Salmon - New Year's Eve\
\f0\b0\fs24 Boulder Theater, Boulder, Colorado\
December 31, 1998\
\
1. «Pasta on the Mountain»\
2. «Dance on Your Head»\
3. «Better»\
4. «Zombie Jamboree»\
5. «Euphoria»\
6. «Bird Call»\
7. «Up on the Hill»\
8. (countdown)\
9. «Auld Lang Syne»\
10. «Rueben's Train|Reuben's Train»\
11. «Whiskey Before Breakfast»\
}
""", eol="\n")
    c.audio(d, seq("salmonNYE98_{t}.mp3", [11]), codec="mp3", kbps=224)
    c.show(d, "Leftover Salmon", "1998-12-31", "Boulder Theater", "Boulder", "CO", s[:7] + ["Countdown"] + s[7:])


@case("utf16-notepad-text")
def _(c):
    d = "kimock/steve kimock band - 11.17.2001 - ogden theatre"
    s = c.text(f"{d}/New Text Document.txt", """
Steve Kimock Band
Ogden Theatre, Denver, CO
November 17, 2001

I
«Tangled Hangers»
«Cole's Law»
«High & Lonesome»
«Kissin' the Boo Boo»
II
«Hillbillies on PCP»
«You're the One»
«Avalon»
«Five B4 Funk»
""", enc="utf-16")
    c.audio(d, seq("SKB d{d} t{t}.flac", [4, 4]), span=(500, 1400))
    c.show(d, "Steve Kimock Band", "2001-11-17", "Ogden Theatre", "Denver", "CO", s)


@case("many-other-dates-in-the-lineage")
def _(c):
    d = "nrps1972-05-01.fm.0911"
    s = c.text(f"{d}/nrps1972-05-01_INFO.txt", """
New Riders of the Purple Sage
May 1, 1972
Olympia Theatre? -- no: "Bickershaw" is 5/7. This is Rheinhalle, Dusseldorf per the DJ.

LINEAGE
FM broadcast (aired 1973-02-20) > Teac reel
Reel > cassette dub made in 1981
Cassette > DAT 1994-08-09
DAT > CDR 11/02/1999
CDR > EAC > FLAC 2009-11-14 (this fileset)
md5s remade 2011-03-30 after I renamed the files

01 «Hello Mary Lou»
02 «Rainbow»
03 «Henry»
04 «Portland Woman»
05 «Truck Drivin' Man»
06 «Glendale Train»
07 «Louisiana Lady»
08 «Last Lonely Eagle»
09 «Willie and the Hand Jive»
""")
    c.audio(d, seq("nrps1972-05-01t{t:02}.flac", [9]), span=(170, 480))
    c.show(d, "New Riders of the Purple Sage", "1972-05-01", "Rheinhalle", "Düsseldorf", "Germany", s)


@case("mislabeled-date-corrected-in-text")
def _(c):
    d = "gd73-11-10.aud.vernon.flac16"
    s = c.text(f"{d}/gd73-11-10.txt", """
Grateful Dead
Winterland Arena
San Francisco, CA
November 10, 1973

(Set 2 only)

** This circulated for years as 11/9/73. It is NOT 11/9. The Weather Report on that tape is a different one.
   If you have a set labeled gd73-11-09.aud.vernon throw the label away and keep the discs. **

01 «Playing in the Band» ->
02 «Uncle John's Band» ->
03 «Morning Dew» ->
04 «Uncle John's Band» ->
05 «Playing in the Band»
06 «Stella Blue»
07 «El Paso»
08 «Eyes of the World» ->
09 «Sugar Magnolia»
""", eol="\n")
    c.audio(d, seq("gd73-11-09s2t{t:02}.flac", [9]), span=(290, 1000))
    c.show(d, "Grateful Dead", "1973-11-10", "Winterland Arena", "San Francisco", "CA", s)


@case("chatty-taper-diary")
def _(c):
    d = "2010_08_14 Punch Brothers"
    s = c.text(f"{d}/how it went.txt", """
Punch Brothers at the Ryman (Nashville TN), Saturday August 14th 2010

We left Bowling Green at 3, sat in traffic, and I still made it in time to clamp to the balcony rail. The usher asked what the
"fuzzy things" were and I said they were for the wind, which there was none of, but she let it go. Two cough
drops saved the day during Alex.

They opened with «Punch Bowl» (track 1) and went right into «You Are» (2). Then «Alex» (3), «Rye Whiskey» (4) and
a tune Noam called «Watch 'at Breakdown» (5). «Next to the Trash» was 6, «Missy» 7 and «This Is the Song (Good Luck)» 8.
After that came the long one, «The Blind Leaving the Blind: 1st Movement» which I've left as a single file (9).
«Don't Need No» (10) ended it and the encore was «Reptilia» (11).

mk4s > v3 > 744t. 24/96 masters if anybody wants them.
""", eol="\n")
    c.audio(d, seq("pb-ryman-{t:02}.flac", [11]), secs=clock("4:10 4:52 5:33 5:01 3:58 4:20 5:16 5:48 12:07 4:44 4:29"))
    c.show(d, "Punch Brothers", "2010-08-14", "Ryman Auditorium", "Nashville", "TN", s)


@case("blanks-and-postage-text-with-setlist-last")
def _(c):
    d = "cake0897"
    s = c.text(f"{d}/B+P RULES.txt", """
B+P RULES - READ FIRST
1. Send 1 blank and a bubble mailer with correct postage
2. Name brand discs only, no paper labels, no "TDK gold" copies
3. Do not write on my envelope
4. No jewel cases!!
5. Burn DAO (disc at once), not TAO

THIS IS WHAT YOU GET:
CAKE
Aug 22 1997, Bimbo's 365 Club, San Francisco, California
1. «Frank Sinatra»
2. «The Distance»
3. «Friend Is a Four Letter Word»
4. «Italian Leather Sofa»
5. «Daria»
6. «Stickshifts and Safetybelts»
7. «Jolene»
8. «Rock 'n' Roll Lifestyle»
9. «Nugget»
10. «I Will Survive»
""")
    c.audio(d, seq("cake{t:02}.shn", [10]), codec="shorten", span=(150, 420))
    c.show(d, "Cake", "1997-08-22", "Bimbo's 365 Club", "San Francisco", "CA", s)


@case("master-list-at-the-root")
def _(c):
    root = "Ween"
    c.text(f"{root}/00 my ween list.txt", """
MY WEEN SHOWS (updated 4/6/04)

12/6/98    First Avenue, Minneapolis MN         SBD     1 cd    A
2/20/00    State Theatre, Falls Church VA       AUD     1 cd    B+  (crowd talks a lot)
11/14/03   Vic Theatre, Chicago IL              FM      1 cd    A+
wanted: anything 1992!!
""")
    for sub, day, v, city, st, names in [
        ("12-6-98", "1998-12-06", "First Avenue", "Minneapolis", "MN", """
1 «Mutilated Lips».mp3
2 «The Golden Eel».mp3
3 «Take Me Away».mp3
4 «Ocean Man».mp3
5 «Voodoo Lady».mp3
6 «Buckingham Green».mp3
7 «Roses Are Free».mp3"""),
        ("2-20-00", "2000-02-20", "State Theatre", "Falls Church", "VA", """
1 «Even If You Don't».mp3
2 «Bananas and Blow».mp3
3 «Stay Forever».mp3
4 «Pandy Fackler».mp3
5 «The Grobe».mp3
6 «Waving My Dick in the Wind».mp3"""),
        ("11-14-03", "2003-11-14", "Vic Theatre", "Chicago", "IL", """
1 «Zoloft».mp3
2 «Transdermal Celebration».mp3
3 «Chocolate Town».mp3
4 «Among His Tribe».mp3
5 «Happy Colored Marbles».mp3
6 «If You Could Save Yourself (You'd Save Us All)».mp3""")]:
        s = c.audio(f"{root}/{sub}", names, codec="mp3", kbps=192)
        c.show(f"{root}/{sub}", "Ween", day, v, city, st, s)


@case("one-text-for-a-two-night-run")
def _(c):
    root = "jj2003-05-23+24 (Jazz Aspen weekend)"
    s = c.text(f"{root}/both nights.txt", """
John Scofield Band "Uberjam"
Belly Up... I mean the Double Diamond, Aspen, Colorado
Mics: Earthworks SR77 > MP-1 > D8

FRIDAY May 23, 2003
f1 «Acidhead»
f2 «Ideofunk»
f3 «Jungle Fiction»
f4 «Offspring»
f5 «Snap Crackle Pop»
f6 «Lucky for Her»

SATURDAY May 24, 2003
s1 «Thikhathali»
s2 «Freakin' Disco»
s3 «I Brake 4 Monster Booty»
s4 «Green Tea»
s5 «Uberjam»
s6 «Animal Farm»
s7 «Polo Towers»
""")
    c.audio(f"{root}/fri", seq("f{t}.flac", [6]), span=(400, 900))
    c.audio(f"{root}/sat", seq("s{t}.flac", [7]), span=(400, 900))
    c.show(f"{root}/fri", "John Scofield Band", "2003-05-23", "Double Diamond", "Aspen", "CO", s[:6])
    c.show(f"{root}/sat", "John Scofield Band", "2003-05-24", "Double Diamond", "Aspen", "CO", s[6:])


@case("partial-mp3-copy-of-a-full-show")
def _(c):
    a = "Gov't Mule/mule2000-12-30.sbd.flac"
    s = c.text(f"{a}/mule2000-12-30.txt", """
Gov't Mule
12/30/2000
Roseland Ballroom
New York, NY

SBD > ADAT > mastered in Cool Edit > CDR > FLAC

101 «Bad Little Doggie»
102 «Blind Man in the Dark»
103 «Life Before Insanity»
104 «Larger Than Life»
105 «No Need to Suffer»
106 «Thorazine Shuffle»
201 «Mule»
202 «Fallen Down»
203 «The Other One Jam»
204 «Fallen Down»
205 «Sco-Mule»
206 «Soulshine»
301 «Afro Blue»
302 «Simple Man»
""")
    c.audio(a, seq("mule2000-12-30-d{d}t{t:02}.flac", [6, 6, 2]), span=(300, 1000))
    b = "Gov't Mule/faves"
    pick = [5, 11, 13]
    old = [f for f in c.files if f.get("audio")]
    for n, i in enumerate(pick, 1):
        x = old[i]["audio"]
        c.audio(b, [f"mule - {s[i]}.mp3"], codec="mp3", secs=[x["frames"] / 44100], title=[s[i]], artist="Gov't Mule",
                album="Roseland 12-30-00")
    c.show(a, "Gov't Mule", "2000-12-30", "Roseland Ballroom", "New York", "NY", s)
    c.show(b, "Gov't Mule", "2000-12-30", "Roseland Ballroom", "New York", "NY", ["Afro Blue", "Soulshine", "Thorazine Shuffle"][::-1],
           dup=a)


@case("peel-session")
def _(c):
    d = "PJ Harvey - Peel Session 1993-03-02"
    s = c.audio(d, """
01 - «Primed and Ticking».flac
02 - «Claudine the Inflatable One».flac
03 - «Wang Dang Doodle».flac
04 - «Naked Cousin».flac
""", artist="PJ Harvey", album="John Peel Session, BBC Maida Vale Studios, London", track=True, date="1993",
        other={"GENRE": "Alternative"}, span=(150, 260))
    c.show(d, "PJ Harvey", "1993-03-02", "BBC Maida Vale Studios", "London", "England", s)


@case("jazz-club-two-shows-single-folder")
def _(c):
    d = "Bill Evans Trio Village Vanguard 1974 jan 12"
    s = c.text(f"{d}/be74.txt", """
BILL EVANS TRIO (Eddie Gomez, Marty Morell)
Village Vanguard, NYC, Saturday January 12, 1974

1st show, 9:30 pm
 e1. «Morning Glory»
 e2. «Up with the Lark»
 e3. «Twelve Tone Tune Two»
 e4. «Very Early»
 e5. «Sugar Plum»
2nd show, 11:30 pm
 l1. «Yesterday I Heard the Rain»
 l2. «Time Remembered»
 l3. «My Romance»
 l4. «When Autumn Comes»
 l5. «T.T.T. (Twelve Tone Tune)»
 l6. «Waltz for Debby»

private tape, table mic, plenty of ice cubes
""")
    c.audio(d, seq("vv_e{t}.flac", [5]) + seq("vv_l{t}.flac", [6]), span=(260, 560), ch=1)
    p = c.paths(d)
    x = ("Bill Evans Trio", "1974-01-12", "Village Vanguard", "New York", "NY")
    c.show(d, *x, s[:5], files=p[:5], day="early")
    c.show(d, *x, s[5:], files=p[5:], day="late")


@case("acoustic-opener-in-its-own-folder")
def _(c):
    root = "Lucinda Williams 2001-08-03 Portland OR (w. opener)"
    s = c.text(f"{root}/info.txt", """
Lucinda Williams
August 3, 2001
Roseland Theater, Portland, Oregon

AUD: Sonic Studios DSM-6S > PA-6LC > Sony D8

MAIN SET
 1 «Drunken Angel»
 2 «Metal Firecracker»
 3 «I Lost It»
 4 «Essence»
 5 «Blue»
 6 «Out of Touch»
 7 «Joy»
 8 «Get Right with God»
 9 «Changed the Locks»

"opener" folder: Todd Snider, solo acoustic, 35 min
 1 «Alright Guy»
 2 «Beer Run»
 3 «I Can't Complain»
 4 «Statistician's Blues»
 5 «D.B. Cooper»
""")
    c.audio(f"{root}/main", seq("lw{t:02}.flac", [9]))
    c.audio(f"{root}/opener", seq("ts{t:02}.flac", [5]))
    v = ("2001-08-03", "Roseland Theater", "Portland", "OR")
    c.show(f"{root}/main", "Lucinda Williams", *v, s[:9])
    c.show(f"{root}/opener", "Todd Snider", *v, s[9:])


@case("homemade-best-of-many-dates")
def _(c):
    d = "Dead 72 Euro favorites (my mix)"
    t = ["China Cat Sunflower", "I Know You Rider", "Jack Straw", "He's Gone", "Bertha"]
    al = ["1972-05-03 Olympia Theatre, Paris, France", "1972-05-03 Olympia Theatre, Paris, France",
          "1972-05-11 Civic Hall, Rotterdam, Netherlands", "1972-05-10 Concertgebouw, Amsterdam, Netherlands",
          "1972-05-24 Lyceum Theatre, London, England"]
    c.audio(d, [f"{i}. {x}.mp3" for i, x in enumerate(t, 1)], codec="mp3", title=t, artist="Grateful Dead", album=al,
            comment="mix for the drive to Bend")
    p = c.paths(d)
    c.show(d, "Grateful Dead", "1972-05-03", "Olympia Theatre", "Paris", "France", t[:2], files=p[:2])
    c.show(d, "Grateful Dead", "1972-05-11", "Civic Hall", "Rotterdam", "Netherlands", t[2:3], files=p[2:3])
    c.show(d, "Grateful Dead", "1972-05-10", "Concertgebouw", "Amsterdam", "Netherlands", t[3:4], files=p[3:4])
    c.show(d, "Grateful Dead", "1972-05-24", "Lyceum Theatre", "London", "England", t[4:], files=p[4:])


@case("band-and-year-only")
def _(c):
    d = "tapes to sort/Uncle Tupelo 1992 aud"
    c.audio(d, seq("side {d} - {t}.wav", [6, 5]), codec="wav")
    c.show(d, "Uncle Tupelo", None, None, None, None, None, partialDate="1992")


@case("string-dusters-clean")
def _(c):
    d = "isd2013-02-09.neumann.flac1644"
    s = c.text(f"{d}/isd2013-02-09.txt", """
The Infamous Stringdusters
2013-02-09
Mr. Small's Theatre
Millvale, PA

Neumann AK40/LC3/KM100 (ORTF, 8.5 ft, center) > Lunatec V3 > R-44 (24/48)
R44 > Adobe Audition CS6 > CD Wave 1.98 > TLH > flac 16/44.1

[Set One] 01:12:33
01 «Fork in the Road»
02 «You Can't Stop the Changes»
03 «No More to Leave You Behind»
04 «The Hitchhiker»
05 «Sunny Side of the Mountain»
06 «Get It While You Can»
07 «Fearless»

[Set Two] 01:21:09
08 «Machines»
09 «17 Cents»
10 «Rainbows»
11 «Magic No. 9»
12 «Well, Well»
13 «Blackrock»
14 «Fire»

[Encore]
15 «Home of the Red Fox»
""", eol="\n")
    c.audio(d, seq("isd2013-02-09t{t:02}.flac", [15]))
    c.sums(d, "isd2013-02-09.ffp.txt")
    c.sums(d, "isd2013-02-09.md5.txt", "md5")
    c.show(d, "The Infamous Stringdusters", "2013-02-09", "Mr. Small's Theatre", "Millvale", "PA", s)


@case("lcd-soundsystem-web-stream-rip")
def _(c):
    d = "LCD Soundsystem - Live at Terminal 5, New York 2016-05-13 (webcast)"
    t = ["Us v Them", "Daft Punk Is Playing at My House", "I Can Change", "Get Innocuous!", "Movement",
         "You Wanted a Hit", "Someone Great", "Losing My Edge", "Home", "New York, I Love You but You're Bringing Me Down",
         "Dance Yrself Clean", "All My Friends"]
    c.audio(d, [f"LCD Soundsystem - {i:02} {x}.m4a" for i, x in enumerate(t, 1)], codec="aac", kbps=128, rate=48000, title=t,
            artist="LCD Soundsystem", album="2016-05-13 Terminal 5, New York, NY", track=True, disc=1, date="2016-05-13",
            span=(290, 640))
    c.show(d, "LCD Soundsystem", "2016-05-13", "Terminal 5", "New York", "NY", t)


@case("johnny-cash-shoebox-cassette")
def _(c):
    d = "Dad's cassettes/Johnny Cash State Fair (Allentown, Pa.) Aug 9 1979"
    s = c.audio(d, """
Side 1 - 01 «Ring of Fire».wav
Side 1 - 02 «Folsom Prison Blues».wav
Side 1 - 03 «Sunday Morning Coming Down».wav
Side 1 - 04 «(Ghost) Riders in the Sky».wav
Side 1 - 05 «One Piece at a Time».wav
Side 2 - 01 «Jackson» (w June).wav
Side 2 - 02 «If I Were a Carpenter» (w June).wav
Side 2 - 03 «Orange Blossom Special».wav
Side 2 - 04 «I Walk the Line».wav
Side 2 - 05 «Daddy Sang Bass».wav
""", codec="wav", ch=1, span=(110, 290))
    c.show(d, "Johnny Cash", "1979-08-09", "State Fair", "Allentown", "PA", s)


@case("lotus-numbers-continue-across-discs")
def _(c):
    d = "lotus2006-04-21"
    s = c.text(f"{d}/lotus2006-04-21.txt", """
Lotus
Theatre of Living Arts, Philadelphia, PA
2006.04.21

busman BSC1 k1 > PS02 > ua5 (oade T mod) > jb3
rec & xfer: Marnie Quill

(disc one)
1 «Greet the Mind»
2 «Jump Off»
3 «Shimmer and Out»
4 «Livingston Storm»
5 «Spiritualize»
(disc two)
6 «Nematode»
7 «Umbilical Moonrise»
8 «Flower Sermon»
9 «Sunrain»
(disc three)
10 «Suitcases»
11 «Caywood»
""", eol="\n")
    c.audio(d, "lotus060421_d1_01.flac\nlotus060421_d1_02.flac\nlotus060421_d1_03.flac\nlotus060421_d1_04.flac\n"
               "lotus060421_d1_05.flac\nlotus060421_d2_06.flac\nlotus060421_d2_07.flac\nlotus060421_d2_08.flac\n"
               "lotus060421_d2_09.flac\nlotus060421_d3_10.flac\nlotus060421_d3_11.flac", span=(420, 1150))
    c.show(d, "Lotus", "2006-04-21", "Theatre of Living Arts", "Philadelphia", "PA", s)


@case("grateful-dead-soundcheck-and-set-files")
def _(c):
    d = "gd89-07-17sbd"
    s = c.text(f"{d}/GD89-07-17.TXT", """
GRATEFUL DEAD
ALPINE VALLEY MUSIC THEATRE
EAST TROY, WI
7/17/89

SOUNDCHECK
  «WALKING BLUES|Walking Blues»
  «HEY JUDE FINALE|Hey Jude Finale»
SET 1
  «LET THE GOOD TIMES ROLL|Let the Good Times Roll»
  «FEEL LIKE A STRANGER|Feel Like a Stranger»
  «LOSER|Loser»
  «JUST LIKE TOM THUMB'S BLUES|Just Like Tom Thumb's Blues»
  «DEAL|Deal»
SET 2
  «SCARLET BEGONIAS|Scarlet Begonias» > «FIRE ON THE MOUNTAIN|Fire on the Mountain»
  «TRUCKIN|Truckin'» > «TERRAPIN STATION|Terrapin Station»
  «DRUMZ|Drums» > «SPACE|Space» > «THE WHEEL|The Wheel»
  «NOT FADE AWAY|Not Fade Away»
ENCORE
  «BLACK MUDDY RIVER|Black Muddy River»
""")
    c.audio(d, ["sc-1.shn", "sc-2.shn"] + seq("s1-{t}.shn", [5]) + seq("s2-{t}.shn", [8]) + ["x-enc.shn"], codec="shorten")
    c.show(d, "Grateful Dead", "1989-07-17", "Alpine Valley Music Theatre", "East Troy", "WI", s)


@case("apple-double-and-resource-forks")
def _(c):
    d = "Shares/USB STICK/jason isbell 2014-04-04 (paramount, austin)"
    t = ["Stockholm", "Flying Over Water", "Tour of Duty", "Decoration Day", "Live Oak", "Goddamn Lonely Love",
         "Traveling Alone", "Alabama Pines", "Cover Me Up", "Outfit", "Codeine", "Super 8"]
    c.audio(d, [f"{i:02} {x}.mp3" for i, x in enumerate(t, 1)], codec="mp3", kbps=320, artist="Jason Isbell", title=t, track=True)
    for i, x in enumerate(t, 1):
        c.files.append({"path": f"{d}/._{i:02} {x}.mp3", "size": 4096})
    c.junk("Shares/USB STICK/.DS_Store", "Shares/USB STICK/.Spotlight-V100/Store.db")
    c.show(d, "Jason Isbell", "2014-04-04", "Paramount", "Austin", None, t)


@case("sepultura-brazil-day-first-over-12")
def _(c):
    d = "SEPULTURA_Sao_Paulo_Praca_Charles_Miller_11.05.1991"
    s = c.text(f"{d}/leia.txt", """
SEPULTURA ao vivo
Praça Charles Miller (Pacaembu), São Paulo/SP - Brasil
sábado, 11 de maio de 1991

1- «Arise»
2- «Mass Hypnosis»
3- «Inner Self»
4- «Dead Embryonic Cells»
5- «Desperate Cry»
6- «Beneath the Remains»
7- «Escape to the Void»
8- «Troops of Doom»
9- «Orgasmatron»

fita K7 1a geração, público
""", enc="utf-8")
    c.audio(d, seq("faixa{t}.mp3", [9]), codec="mp3", kbps=128)
    c.show(d, "Sepultura", "1991-05-11", "Praça Charles Miller", "São Paulo", "Brazil", s)


@case("john-hartford-minimal-m3u")
def _(c):
    d = "hartford_oct_1977"
    names = """
hartford_01_«steamboat whistle blues|Steamboat Whistle Blues».mp3
hartford_02_«gentle on my mind|Gentle on My Mind».mp3
hartford_03_«tater tate and allen munde|Tater Tate and Allen Munde».mp3
hartford_04_«julia belle swain|The Julia Belle Swain».mp3
hartford_05_«skippin in the mississippi dew|Skippin' in the Mississippi Dew».mp3
hartford_06_«in tall buildings|In Tall Buildings».mp3
"""
    s = c.audio(d, names, codec="mp3")
    import kit
    c.text(f"{d}/play.m3u", "\n".join(kit.strip(x) for x in kit.lines(names)))
    c.text(f"{d}/readme.txt", "john hartford, solo w/ plywood. mccabe's guitar shop santa monica ca. 10/14/77 late show")
    c.show(d, "John Hartford", "1977-10-14", "McCabe's Guitar Shop", "Santa Monica", "CA", s, day="late")
