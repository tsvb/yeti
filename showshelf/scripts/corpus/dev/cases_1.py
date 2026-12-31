from kit import case, clock, seq


@case("gd-shn-two-disc")
def _(c):
    d = "gd1978-11-14.sbd.walstone.9114.sbeok.shnf"
    s = c.text(f"{d}/gd78-11-14.txt", """
Grateful Dead
Boston Music Hall
Boston, MA
November 14, 1978

Source: MSR > C > DAT > CD > EAC > SHN
Transfer and tracking: H. Walstone

Disc One
1. «Jack Straw»
2. «They Love Each Other»
3. «Cassidy»
4. «Row Jimmy»
5. «New Minglewood Blues»
6. «Loser»
7. «Looks Like Rain»
8. «Stagger Lee»
9. «Passenger»

Disc Two
1. «Scarlet Begonias» >
2. «Fire On The Mountain»
3. «Samson and Delilah»
4. «Terrapin Station» >
5. «Drums» >
6. «Space» >
7. «Truckin'» >
8. «Black Peter» >
9. «Sugar Magnolia»

Notes:
-- small cut in Row Jimmy, tape flip
-- levels wander a little during the first tune
""")
    c.audio(d, seq("gd78-11-14d{d}t{t:02}.shn", [9, 9]), codec="shorten")
    c.sums(d, "gd78-11-14.md5", "md5")
    c.show(d, "Grateful Dead", "1978-11-14", "Boston Music Hall", "Boston", "MA", s)


@case("phish-flac16-aud")
def _(c):
    d = "ph1998-08-14.mk4.flac16"
    s = c.text(f"{d}/ph1998-08-14.txt", """
Phish
1998-08-14
Coral Sky Amphitheatre
West Palm Beach, FL

Source: Neumann km140 > Lunatec V2 > Apogee AD1000 > DA-P1 (16/44.1)
Location: FOB, 9th row, left of center, stand at 7 feet
Taper: Kip Dorrance
Transfer: DA-P1 > ZA2 > Sound Forge 4.5 > CDWav > FLAC level 8

Set I
d1t01 - crowd / «Tube»
d1t02 - «Funky Bitch»
d1t03 - «Guyute»
d1t04 - «Fikus»
d1t05 - «Billy Breathes»
d1t06 - «Maze»
d1t07 - «Possum»
d1t08 - «Character Zero»

Set II
d2t01 - «Birds of a Feather» ->
d2t02 - «Wolfman's Brother»
d2t03 - «Brian and Robert»
d2t04 - «Mike's Song» ->
d2t05 - «Simple» ->
d2t06 - «Weekapaug Groove»

d3t01 - «Loving Cup»
d3t02 - E: «Bold As Love»
""")
    c.audio(d, seq("ph1998-08-14d{d}t{t:02}.flac", [8, 6, 2]), span=(200, 900))
    c.sums(d, "ph1998-08-14.ffp.txt", "ffp")
    c.show(d, "Phish", "1998-08-14", "Coral Sky Amphitheatre", "West Palm Beach", "FL", s)


@case("billy-strings-tagged-no-text")
def _(c):
    d = "Billy Strings - 2022-02-05 - Asheville, NC"
    s = c.audio(d, """
01 - «Dust in a Baggie».flac
02 - «Red Daisy».flac
03 - «While I'm Waiting Here».flac
04 - «Pyramid Country».flac
05 - «Must Be Seven».flac
06 - «Show Me the Door».flac
07 - «Home».flac
08 - «Everything's the Same».flac
09 - «Hide and Seek».flac
10 - «Know It All».flac
11 - «Fire Line».flac
12 - «Away From the Mire».flac
""", bits=24, rate=48000, artist="Billy Strings", album="2022-02-05 ExploreAsheville.com Arena, Asheville, NC",
        date="2022-02-05", track=True,
        title=["Dust in a Baggie", "Red Daisy", "While I'm Waiting Here", "Pyramid Country", "Must Be Seven",
               "Show Me the Door", "Home", "Everything's the Same", "Hide and Seek", "Know It All", "Fire Line",
               "Away From the Mire"], pic=True)
    c.junk(f"{d}/cover.jpg")
    c.show(d, "Billy Strings", "2022-02-05", "ExploreAsheville.com Arena", "Asheville", "NC", s)


@case("springsteen-cd1-cd2-dayfirst")
def _(c):
    d = "Bruce Springsteen & The E Street Band - Gothenburg 04.06.2005 night"
    s = c.text(f"{d}/BRUCE.TXT", """
BRUCE SPRINGSTEEN
Solo acoustic, "Devils & Dust" tour
Scandinavium, Göteborg, Sweden
Saturday 4th June 2005

Audience recording, front of balcony
Sound Professionals binaurals > Sony MZ-NH1 > SonicStage > WAV > FLAC (Level 6)

CD 1
01 «My Beautiful Reward»
02 «Reason to Believe»
03 «Devils & Dust»
04 «Empty Sky»
05 «Long Time Comin'»
06 «Silver Palomino»
07 «The River»
08 «Nebraska»
09 «Tunnel of Love»

CD 2
01 «Maria's Bed»
02 «Part Man, Part Monkey»
03 «Highway 29»
04 «Reno»
05 «Racing in the Street»
06 «The Rising»
07 «Further On (Up the Road)»
08 «Jesus Was an Only Son»
09 «The Promised Land»

Do NOT sell this. Trade it, copy it, give it to your mother.
""", enc="latin-1")
    c.audio(f"{d}/CD1", seq("Track{t:02}.flac", [9]))
    c.audio(f"{d}/CD2", seq("Track{t:02}.flac", [9]))
    c.show([f"{d}/CD1", f"{d}/CD2"], "Bruce Springsteen", "2005-06-04", "Scandinavium", "Göteborg", "Sweden", s)


@case("dylan-european-taper")
def _(c):
    d = "bd2003-11-10"
    s = c.text(f"{d}/info.txt", """
Bob Dylan and his Band
Westfalenhalle 1
Dortmund, Germany
10. November 2003

Taper : Rheinlander
Equipment : Core Sound HEB > Sony D100 (SP)
Lineage : D100 > Terratec DMX6 > WaveLab > CD-R(1) > EAC (secure) > FLAC

Disc 1 (63:41)
 1. «To Be Alone with You»
 2. «The Times They Are A-Changin'»
 3. «Cry A While»
 4. «Desolation Row»
 5. «Things Have Changed»
 6. «Dignity»
 7. «Highway 61 Revisited»
 8. «Every Grain of Sand»

Disc 2 (55:20)
 1. «Honest With Me»
 2. «The Lonesome Death of Hattie Carroll»
 3. «Tweedle Dee & Tweedle Dum»
 4. «Love Sick»
 5. «Summer Days»
 (encore)
 6. «Cat's in the Well»
 7. «Like a Rolling Stone»
 8. «All Along the Watchtower»

Line-up: Bob Dylan (vocal, piano, harmonica), Freddie Koella (guitar), Larry Campbell (guitar,
mandolin, steel), Tony Garnier (bass), George Recile (drums)
""", eol="\n")
    c.audio(d, seq("bd2003-11-10 d{d} t{t:02}.flac", [8, 8]))
    c.show(d, "Bob Dylan", "2003-11-10", "Westfalenhalle 1", "Dortmund", "Germany", s)


@case("metallica-folder-and-titles-only")
def _(c):
    d = "Metallica/1989-06-19 Shoreline Amphitheatre, Mountain View CA [AUD]"
    s = c.audio(d, """
101-«Blackened».mp3
102-«For Whom the Bell Tolls».mp3
103-«Welcome Home (Sanitarium)».mp3
104-«Harvester of Sorrow».mp3
105-«The Four Horsemen».mp3
106-«The Thing That Should Not Be».mp3
107-«Bass Solo».mp3
108-«Master of Puppets».mp3
109-«Fade to Black».mp3
201-«Seek & Destroy».mp3
202-«...And Justice for All».mp3
203-«One».mp3
204-«Creeping Death».mp3
205-«Guitar Solo».mp3
206-«Battery».mp3
207-«Last Caress».mp3
208-«Am I Evil».mp3
""", codec="mp3", kbps=256)
    c.show(d, "Metallica", "1989-06-19", "Shoreline Amphitheatre", "Mountain View", "CA", s)


@case("pearl-jam-itunes-library")
def _(c):
    d = "iTunes Music/Pearl Jam/7_3_03 - Great Woods, Mansfield MA"
    t = ["Long Road", "Of The Girl", "Interstellar Overdrive/Corduroy", "Save You", "Do The Evolution", "Hail, Hail",
         "Love Boat Captain", "I Am Mine", "Nothingman", "Given To Fly", "Even Flow", "Present Tense", "Daughter",
         "Black", "Alive"]
    c.audio(d, [f"{i:02} {x.replace('/', '_')}.m4a" for i, x in enumerate(t, 1)], codec="aac", title=t,
            artist="Pearl Jam", album="7/3/03 - Great Woods, Mansfield MA", track=True, date="2003", pic=True)
    c.show(d, "Pearl Jam", "2003-07-03", "Great Woods", "Mansfield", "MA", t)


@case("wsp-fob-lowercase-text")
def _(c):
    d = "wsp2001-07-20.schoeps.flac"
    s = c.text(f"{d}/wsp2001-07-20.txt", """
widespread panic
oak mountain amphitheatre
pelham, al
07/20/01

schoeps mk41 (fob, 40' back, dead center) > vms 02ib > sbm1 > d8

disc 1
1.  «ain't life grand|Ain't Life Grand»
2.  «can't get high|Can't Get High»
3.  «pigeons|Pigeons»
4.  «holden oversoul|Holden Oversoul» >
5.  «stop-go|Stop-Go»
6.  «blackout blues|Blackout Blues»
7.  «porch song|Porch Song»

disc 2
1.  «surprise valley|Surprise Valley» >
2.  «driving song|Driving Song» >
3.  «disco|Disco» >
4.  «driving song|Driving Song»
5.  «blue indian|Blue Indian»
6.  «drums|Drums» >
7.  «fishwater|Fishwater»

disc 3
1.  «chilly water|Chilly Water»
encore:
2.  «city of dreams|City of Dreams»
3.  «love tractor|Love Tractor»
""", eol="\n")
    c.audio(d, seq("wsp2001-07-20d{d}t{t}.flac", [7, 7, 3]))
    c.junk(f"{d}/.DS_Store")
    c.show(d, "Widespread Panic", "2001-07-20", "Oak Mountain Amphitheatre", "Pelham", "AL", s)


@case("moe-titles-in-names-and-tags-agree")
def _(c):
    d = "moe. 1999-10-30 Roseland Ballroom, New York, NY"
    t = ["Plane Crash", "Akimbo", "Rebubula", "Spine of a Dog", "Buster", "Four", "Timmy Tucker", "Recreational Chemistry",
         "Moth", "Meat", "Seat of My Pants"]
    c.audio(d, [f"moe1999-10-30 {i:02} {x}.flac" for i, x in enumerate(t, 1)], title=t, artist="moe.",
            album="1999-10-30 Roseland Ballroom, New York, NY", track=True, date="1999-10-30", span=(300, 1300))
    c.text(f"{d}/moe1999-10-30.txt", """
moe.
Roseland Ballroom, NYC
10-30-99

Source: SBD > DAT > ? > CDR > EAC > FLAC

Plane Crash
Akimbo >
Rebubula
Spine of a Dog >
Buster
Four

Timmy Tucker >
Recreational Chemistry
Moth
Meat >
Seat of My Pants
""")
    c.show(d, "moe.", "1999-10-30", "Roseland Ballroom", "New York", "NY", t)


@case("yonder-typos-and-abbrev-states")
def _(c):
    d = "ymsb2004-02-20"
    s = c.text(f"{d}/ymsb2004-02-20_info.txt", """
YMSB 2-20-04
Mishawaka Ampitheatre ... NO WAIT it was the Aggie Theatre, Ft. Collins, Colorado
(sorry, wrong label on my dat)

akg 460/ck61 >sonic modsm-6 > d100

set one:
t01 «Sideshow Blues»
t02 «40 Miles from Denver»
t03 «Hill Country Girl»
t04 «Steep Grade Sharp Curves»
t05 «Mental Breakdown»
t06 «Shody Grove|Shady Grove»
t07 «Loved You Enouhg|Loved You Enough»
t08 «Half Moon Rising»

set two:
t09 «Traffic Jam» >
t10 «New Horizons» >
t11 «Traffic Jam»
t12 «Raleigh And Spencer»
t13 «Kentucky Mandolin»
t14 «On The Run» >
t15 «Follow Me Down To The Riverside»

enc:
t16 «Boatman's Dance»
""")
    c.audio(d, seq("ymsb2004-02-20t{t:02}.flac", [16]))
    c.sums(d, "ymsb2004-02-20.md5", "md5")
    c.show(d, "Yonder Mountain String Band", "2004-02-20", "Aggie Theatre", "Fort Collins", "CO", s)


@case("wilco-matrix-24bit")
def _(c):
    d = "wilco2009-06-27.mtx.flac24"
    s = c.text(f"{d}/wilco2009-06-27.txt", """
Wilco
June 27, 2009
Marymoor Park
Redmond, Washington USA

2 source matrix
  Source 1: soundboard feed (mono-ish, vocals up)
  Source 2: MBHO KA200N/603A > Naiant Littlebox > R-44
Both recorded at 24/48, lined up in Reaper and mixed about 60/40.
This is the 24 bit version, there is a 16 bit version for CD burners

01. «Wilco (The Song)»
02. «Bull Black Nova»
03. «You Are My Face»
04. «I Am Trying to Break Your Heart»
05. «One Wing»
06. «A Shot in the Arm»
07. «At Least That's What You Said»
08. «Deeper Down»
09. «Impossible Germany»
10. «Sonny Feeling»
11. «Handshake Drugs»
12. «Jesus, Etc.»
13. «Sky Blue Sky»
14. «Hate It Here»
15. «Theologians»
16. «Hummingbird»

[encore break]

17. «The Late Greats»
18. «Heavy Metal Drummer»
19. «I'm the Man Who Loves You»
""", eol="\n")
    c.audio(d, seq("wilco2009-06-27_{t:02}_24_48.flac", [19]), rate=48000, bits=24, span=(180, 500))
    c.sums(d, "fingerprint.ffp", "ffp")
    c.show(d, "Wilco", "2009-06-27", "Marymoor Park", "Redmond", "WA", s)


@case("radiohead-japan-bootleg-sjis")
def _(c):
    d = "Radiohead - Harajuku Astro (2CD)"
    s = c.text(f"{d}/セットリスト.txt", """
RADIOHEAD  『HARAJUKU ASTRO』
2001年10月4日 日本武道館 東京
Audience Recording / 2CDR

DISC 1
1. «The National Anthem»
2. «Morning Bell»
3. «Airbag»
4. «Lucky»
5. «Knives Out»
6. «Packt Like Sardines in a Crushd Tin Box»
7. «No Surprises»
8. «Dollars and Cents»
9. «Street Spirit (Fade Out)»

DISC 2
1. «Paranoid Android»
2. «Idioteque»
3. «Everything in Its Right Place»
4. «Pyramid Song»
5. «You and Whose Army?»
6. «How to Disappear Completely»

高音質オーディエンス録音。会場の雰囲気もよく伝わります。
""", enc="shift_jis")
    c.audio(f"{d}/DISC 1", seq("{t:02} トラック {t:02}.wav", [9]), codec="wav")
    c.audio(f"{d}/DISC 2", seq("{t:02} トラック {t:02}.wav", [6]), codec="wav")
    c.junk(f"{d}/front.jpg", f"{d}/back.jpg", f"{d}/Thumbs.db")
    c.show([f"{d}/DISC 1", f"{d}/DISC 2"], "Radiohead", "2001-10-04", "Nippon Budokan", "Tokyo", "Japan", s)


@case("goose-24bit-modern-taper")
def _(c):
    d = "goose2021-10-08.dpa4022.24-48"
    s = c.text(f"{d}/goose2021-10-08.dpa4022.txt", """
Goose
2021-10-08
The Salt Shed... kidding, not open yet: Riviera Theatre, Chicago IL

DPA4022 (DINa, rail of balcony) > Sound Devices MixPre-6 II > SD (24/96)
SD > iZotope RX 8 (resample to 48, MBIT+ dither) > Audacity (fades) > xACT 2.53 (align SBs) > flac
recorded, transferred and seeded by Lakeshore Lenny

s1t01. «Butter Rum»
s1t02. «Echo of a Rose»
s1t03. «Tumble»
s1t04. «Rosewood Heart»
s1t05. «Wysteria Lane»
s1t06. «Drive»

s2t01. «Hungersite» >
s2t02. «Arcadia»
s2t03. «SOS»
s2t04. «Madhuvan»
s2t05. «Tomorrow Never Knows» [1]
s2t06. «Empress of Organos»

e: s2t07. «Hot Tea»

[1] The Beatles
""", eol="\n")
    c.audio(d, seq("goose2021-10-08s{d}t{t:02}.flac", [6, 7]), rate=48000, bits=24, span=(300, 1500))
    c.show(d, "Goose", "2021-10-08", "Riviera Theatre", "Chicago", "IL", s)


@case("sts9-dotted-folder-tags-date-only")
def _(c):
    d = "STS9.2005.09.03.Red.Rocks.Morrison.CO"
    s = c.audio(d, """
STS9.2005.09.03.d1t01.«Arigato».mp3
STS9.2005.09.03.d1t02.«Kamuy».mp3
STS9.2005.09.03.d1t03.«Tokyo».mp3
STS9.2005.09.03.d1t04.«Ramone and Emiglio».mp3
STS9.2005.09.03.d1t05.«Moonsocket».mp3
STS9.2005.09.03.d2t01.«Circus».mp3
STS9.2005.09.03.d2t02.«Frequencies Peace 2».mp3
STS9.2005.09.03.d2t03.«Inspire Strikes Back».mp3
STS9.2005.09.03.d2t04.«Baraka».mp3
STS9.2005.09.03.d2t05.«Evasive Maneuvers».mp3
""", codec="mp3", artist="STS9", date="2005", span=(400, 1100))
    c.show(d, "STS9", "2005-09-03", "Red Rocks", "Morrison", "CO", s)


@case("miles-german-radio")
def _(c):
    d = "Jazz/Miles Davis 1971 Berlin FM"
    s = c.text(f"{d}/MilesDavis_Berlin.txt", """
Miles Davis Septet
Berliner Jazztage
Philharmonie, Berlin
6.11.1971

Rundfunkmitschnitt (SFB), sehr gute Qualität
Stereo FM -> Revox A77 -> DAT -> CDR -> FLAC

Miles Davis: Trompete
Gary Bartz: Alt- und Sopransaxophon
Keith Jarrett: E-Piano, Orgel
Michael Henderson: E-Bass
Leon "Ndugu" Chancler: Schlagzeug
Don Alias, Mtume: Percussion

1. Ansage (0:41)
2. «Directions» (12:07)
3. «Honky Tonk» (10:55)
4. «What I Say» (13:32)
5. «Sanctuary» (2:20)
6. «It's About That Time» (15:48)
7. «Yesternow» (14:03)
8. «Funky Tonk» (16:11)
9. «Sanctuary» (0:52)
""", enc="cp1252")
    c.audio(d, seq("miles davis berlin 71 - {t}.flac", [9]),
            secs=clock("0:41 12:07 10:55 13:32 2:20 15:48 14:03 16:11 0:52"))
    c.show(d, "Miles Davis", "1971-11-06", "Philharmonie", "Berlin", "Germany", ["Ansage"] + s)


@case("sci-incident-email-paste")
def _(c):
    d = "sci1997-12-29"
    s = c.text(f"{d}/readme.txt", """
From: "Dale P."
To: tape tree list
Subject: SCI Denver tree, branch 4

Hey everyone, seeds go out tomorrow. Here's the info for your j-cards, please keep it with the discs!

> String Cheese Incident
> Fillmore Auditorium, Denver, CO  12/29/97
>
> sbd > dat > cdr x1
>
> Disc 1:
> 1. «Lonesome Fiddle Blues»
> 2. «Land's End»
> 3. «How Mountain Girls Can Love»
> 4. «Barstool»
> 5. «Texas»
> 6. «Jellyfish»
>
> Disc 2:
> 1. «Black Clouds»
> 2. «Rivertrance»
> 3. «Mouna Bowa»
> 4. «San Jose»
> 5. «Remington Ride»
> 6. «Shine»

If you're missing disc 2 track 4 let me know, the first batch had a bad burn.
Dale
""")
    c.audio(d, seq("sci1997-12-29d{d}t{t:02}.shn", [6, 6]), codec="shorten", span=(250, 900))
    c.show(d, "The String Cheese Incident", "1997-12-29", "Fillmore Auditorium", "Denver", "CO", s)


@case("umphreys-early-late-one-night")
def _(c):
    d = "um2008-01-26 (early and late)"
    s1 = c.text(f"{d}/early/um2008-01-26e.txt", """
Umphrey's McGee
January 26, 2008 -- EARLY SHOW (all ages, 6pm doors)
House of Blues, Cleveland, OH

AT853 > UA5 > Microtrack, balcony rail

1. «Miss Tinkle's Overture»
2. «Higgins»
3. «Words»
4. «Anchor Drops»
5. «Nothing Too Fancy»
6. «Der Bluten Kat»
""")
    c.audio(f"{d}/early", seq("um2008-01-26e_t{t:02}.flac", [6]), span=(300, 1000))
    s2 = c.text(f"{d}/late/um2008-01-26L.txt", """
Umphrey's McGee
January 26, 2008 -- LATE SHOW
House of Blues, Cleveland, OH

AT853 > UA5 > Microtrack, balcony rail

1. «Bridgeless»
2. «Wappy Sprayberry»
3. «Mulche's Odyssey»
4. «In the Kitchen»
5. «JaJunk»
6. «Ringo»
7. «JaJunk»
8. «Slacker»
""")
    c.audio(f"{d}/late", seq("um2008-01-26L_t{t:02}.flac", [8]), span=(300, 1000))
    c.show(f"{d}/early", "Umphrey's McGee", "2008-01-26", "House of Blues", "Cleveland", "OH", s1, day="early")
    c.show(f"{d}/late", "Umphrey's McGee", "2008-01-26", "House of Blues", "Cleveland", "OH", s2, day="late")


@case("tool-no-venue-anywhere")
def _(c):
    d = "Tool - 11-02-1996 - Pomona"
    t = ["Third Eye", "Stinkfist", "Forty Six & 2", "Eulogy", "Undertow", "Prison Sex", "Pushit", "Sober", "Aenema",
         "Opiate"]
    c.audio(d, [f"{i:02}_{x.lower().replace(' ', '_')}.mp3" for i, x in enumerate(t, 1)], codec="mp3", kbps=160, title=t,
            artist="TOOL", comment="traded w/ mike 3/98")
    # Pomona narrows nothing: 11-02 could be read either way, but the place and band are American.
    c.show(d, "Tool", "1996-11-02", None, "Pomona", None, t)


@case("grisman-acoustic-quintet")
def _(c):
    d = "dgq1991-03-16.sbd"
    s = c.text(f"{d}/dgq91-03-16.txt", """
David Grisman Quintet
Freight & Salvage Coffeehouse
Berkeley, California
March 16, 1991 (Saturday)

SBD > PCM > DAT > CDR

David Grisman - mandolin; Jim Kerwin - bass; Joe Craven - percussion & fiddle;
Matt Eakle - flute; Rick Montgomery - guitar

*  «Dawg's Waltz»
*  «Opus 57»
*  «Dawgmatism»
*  «Bluegrass at the Beach»
*  «Swing '42»
*  «Rattlesnake»
*  «Svingin' with Svend»
*  «E.M.D.»
*  «Dawg's Bull»
*  «16/16»

Total time 71:22, fits on one 74 minute disc. Set 2 did not get taped.
""")
    c.audio(d, seq("dgq91-03-16_{t:02}.flac", [10]), span=(230, 560))
    c.show(d, "David Grisman Quintet", "1991-03-16", "Freight & Salvage Coffeehouse", "Berkeley", "CA", s)


@case("unknown-local-band-full-text")
def _(c):
    d = "The Copper Lanterns 08-19-2011"
    s = c.text(f"{d}/notes.txt", """
The Copper Lanterns
Friday, Aug. 19 2011
Muddy Boot Tavern, Eau Claire, Wisconsin
opening for nobody, $5 at the door

Zoom H2 on the pool table

01 «Rhubarb»
02 «Six Dollar Shoes»
03 «Long Way to Menomonie»
04 «Instrumental in A»
05 «Tell It to the Bartender»
06 «Wagon Wheel» (yes, really)
07 «Loading Zone»
08 «Rhubarb (reprise)»
""", eol="\n")
    c.audio(d, seq("STE-{t:03}.mp3", [8]), codec="mp3", kbps=320)
    c.show(d, "The Copper Lanterns", "2011-08-19", "Muddy Boot Tavern", "Eau Claire", "WI", s)


@case("neil-young-solo-tags-lowercase")
def _(c):
    d = "NeilYoung1999-03-20ChicagoTheatreIL"
    t = ["tell me why", "looking forward", "out of control", "albuquerque", "world on a string", "philadelphia",
         "daddy went walkin'", "distant camera", "ambulance blues", "last trip to tulsa", "old man",
         "southern man", "after the gold rush"]
    good = ["Tell Me Why", "Looking Forward", "Out of Control", "Albuquerque", "World on a String", "Philadelphia",
            "Daddy Went Walkin'", "Distant Camera", "Ambulance Blues", "Last Trip to Tulsa", "Old Man", "Southern Man",
            "After the Gold Rush"]
    c.audio(d, seq("ny99-3-20 {t}.flac", [13]), title=t, artist="neil young", album="chicago theatre 3-20-99", track=True)
    c.show(d, "Neil Young", "1999-03-20", "Chicago Theatre", "Chicago", "IL", good)


@case("ratdog-dat-notes")
def _(c):
    d = "rd2002-04-19.dsbd.krawtz.shnf"
    s = c.text(f"{d}/rd2002-04-19.txt", """
RatDog
04/19/02
Beacon Theatre
New York, NY

DSBD > DAT @ 48k > resampled in Samplitude > shn

--- Set 1 ---
101  «Walking Blues» [6:01]
102  «Bury Me Standing» [7:44]
103  «Big Iron» [5:30]
104  «Even So» [8:52]
105  «Odessa» [5:19]
106  «Youngblood|Young Blood» [6:14]
--- Set 2 ---
201  «Me & My Uncle|Me and My Uncle» [4:01]
202  «Friend of the Devil» [8:13]
203  «Playin' in the Band|Playing in the Band» [11:40] >
204  «Eyes of the World» [12:25] >
205  «Bass and Drums» [9:01] >
206  «Wharf Rat» [10:38] >
207  «Playin' in the Band|Playing in the Band» [3:33]
208  «Touch of Grey» [7:02]
""")
    c.audio(d, seq("rd020419d{d}_{t:02}.shn", [6, 8]), codec="shorten",
            secs=clock("6:01 7:44 5:30 8:52 5:19 6:14 4:01 8:13 11:40 12:25 9:01 10:38 3:33 7:02"))
    c.sums(d, "rd020419.md5", "md5")
    c.show(d, "RatDog", "2002-04-19", "Beacon Theatre", "New York", "NY", s)


@case("studio-albums-mixed-with-one-show")
def _(c):
    a = "Music/The Allman Brothers Band/Eat a Peach"
    t = ["Ain't Wastin' Time No More", "Les Brers in A Minor", "Melissa", "Mountain Jam", "One Way Out", "Trouble No More",
         "Stand Back", "Blue Sky", "Little Martha"]
    c.audio(a, [f"{i:02} {x}.m4a" for i, x in enumerate(t, 1)], codec="aac", title=t, artist="The Allman Brothers Band",
            album="Eat a Peach", date="1972-02-12", track=True, pic=True, other={"GENRE": "Rock"})
    b = "Music/Gillian Welch/Time (The Revelator)"
    u = ["Revelator", "My First Lover", "Dear Someone", "Red Clay Halo", "April the 14th, Part 1",
         "I Want to Sing That Rock and Roll", "Elvis Presley Blues", "Ruination Day, Part 2", "Everything Is Free",
         "I Dream a Highway"]
    c.audio(b, [f"{i:02} {x}.m4a" for i, x in enumerate(u, 1)], codec="aac", title=u, artist="Gillian Welch",
            album="Time (The Revelator)", date="2001", track=True, pic=True, other={"GENRE": "Country"})
    s = "Music/The Allman Brothers Band/2003-03-22 Beacon Theatre, New York, NY"
    v = c.audio(s, """
1-01 «Don't Want You No More».flac
1-02 «It's Not My Cross to Bear».flac
1-03 «Statesboro Blues».flac
1-04 «Woman Across the River».flac
1-05 «Hot 'Lanta».flac
2-01 «Dreams».flac
2-02 «Soulshine».flac
2-03 «In Memory of Elizabeth Reed».flac
2-04 «Whipping Post».flac
""", artist="The Allman Brothers Band", span=(200, 1100))
    c.show(s, "The Allman Brothers Band", "2003-03-22", "Beacon Theatre", "New York", "NY", v)
    c.loose(*c.paths(a), *c.paths(b))


@case("two-tapers-same-night")
def _(c):
    root = "Dave Matthews Band/1996-08-17 Gorge"
    a, b = f"{root}/source1 - schoeps", f"{root}/source2 - AKG balcony(?)"
    s1 = c.text(f"{a}/dmb1996-08-17.schoeps.txt", """
Dave Matthews Band
8/17/1996
The Gorge Amphitheatre
George, WA

Schoeps cmc6/mk4 > D7, section 103
seeded by Tuck Averill

D1
01 «Seek Up»
02 «Two Step»
03 «#41»
04 «Lie in Our Graves»
05 «Satellite»
06 «Crash into Me»
D2
01 «Drive In Drive Out»
02 «Warehouse»
03 «Jimi Thing»
04 «Ants Marching»
05 «Tripping Billies»
""")
    c.audio(a, seq("dmb96-08-17 schoeps d{d}t{t:02}.flac", [6, 5]), span=(300, 900))
    s2 = c.text(f"{b}/DMB_Gorge.txt", """
DMB @ the Gorge, Aug 17 '96

AKG C1000s > Sony TCD-D8
Different recording from the Schoeps tape that's going around!! This one has the band intro.

1 intro
2 «Seek Up»
3 «Two Step»
4 «#41»
5 «Lie In Our Graves»
6 «Satellite»
7 «Crash Into Me»
8 «Drive In, Drive Out»
9 «Warehouse»
10 «Jimi Thing»
11 «Ants Marching»
12 «Tripping Billies»
""")
    c.audio(b, seq("DMB_{t:02}.flac", [12]), span=(290, 910))
    c.show(a, "Dave Matthews Band", "1996-08-17", "The Gorge Amphitheatre", "George", "WA", s1)
    c.show(b, "Dave Matthews Band", "1996-08-17", "The Gorge Amphitheatre", "George", "WA", ["Intro"] + s2)


@case("exact-duplicate-in-second-folder")
def _(c):
    d = "live/jgb1983-05-28"
    s = c.text(f"{d}/jgb1983-05-28.txt", """
Jerry Garcia Band
Cape Cod Coliseum
South Yarmouth, MA
5/28/83

Master Cassette (Nak 550) > DAT > CD > FLAC

Set 1:  «Cats Under the Stars», «They Love Each Other», «Mystery Train», «Mississippi Moon», «That's What Love Will Make You Do»
Set 2:  «Rhapsody in Red», «Don't Let Go», «Love in the Afternoon», «Gomorrah», «Midnight Moonlight»
""")
    c.audio(d, seq("jgb1983-05-28t{t:02}.flac", [10]), span=(330, 1000))
    c.copy(d, "live/_unsorted/backup from old laptop/jgb 5-28-83", names=seq("jgb1983-05-28t{t:02}.flac", [10]))
    c.show(d, "Jerry Garcia Band", "1983-05-28", "Cape Cod Coliseum", "South Yarmouth", "MA", s)
    c.show("live/_unsorted/backup from old laptop/jgb 5-28-83", "Jerry Garcia Band", "1983-05-28", "Cape Cod Coliseum",
           "South Yarmouth", "MA", s, dup=d)


@case("flac-and-mp3-of-same-tape")
def _(c):
    a = "DBT/dbt2006-10-12.flac16"
    s = c.text(f"{a}/dbt2006-10-12.txt", """
Drive-By Truckers
2006-10-12
40 Watt Club
Athens, GA

SBD (Mackie tape out) > HHB CDR-830 > EAC > FLAC

01. «Where the Devil Don't Stay»
02. «Aftermath USA»
03. «Carl Perkins' Cadillac»
04. «Marry Me»
05. «Gravity's Gone»
06. «Sink Hole»
07. «Zip City»
08. «The Living Bubba»
09. «Easy on Yourself»
10. «Shut Up and Get on the Plane»
11. «Let There Be Rock»
""", eol="\n")
    c.audio(a, seq("dbt2006-10-12t{t:02}.flac", [11]), span=(190, 460))
    b = "DBT/mp3 for car/Drive-By Truckers - 40 Watt 2006"
    c.copy(a, b, codec="mp3", names=[f"{i:02} - {x}.mp3" for i, x in enumerate(s, 1)], title=s, artist="Drive-By Truckers",
           album="40 Watt 2006", track=True)
    c.show(a, "Drive-By Truckers", "2006-10-12", "40 Watt Club", "Athens", "GA", s)
    c.show(b, "Drive-By Truckers", "2006-10-12", "40 Watt Club", "Athens", "GA", s, dup=a)


@case("king-gizzard-alac-one-digit-dates")
def _(c):
    d = "King Gizzard and the Lizard Wizard 10-2-22 Greek Theatre Berkeley"
    t = ["Rattlesnake", "Honey", "Sleep Drifter", "Ataraxia", "Evil Death Roll", "Ice V", "Magenta Mountain",
         "Gaia", "Predator X", "Organ Farmer", "Head On/Pill"]
    c.audio(d, [f"{i:02}. {x.replace('/', '-')}.m4a" for i, x in enumerate(t, 1)], codec="alac", rate=48000, bits=24, title=t,
            artist="King Gizzard & The Lizard Wizard", album="Live at The Greek Theatre, Berkeley, CA, October 2, 2022",
            track=True, disc=1, date="2022", span=(260, 1100))
    c.show(d, "King Gizzard & the Lizard Wizard", "2022-10-02", "Greek Theatre", "Berkeley", "CA", t)


@case("festival-day-three-bands-one-folder")
def _(c):
    d = "High Sierra 2004"
    a = c.text(f"{d}/hsmf2004 saturday.txt", """
High Sierra Music Festival
Plumas-Sierra Fairgrounds, Quincy CA
Saturday July 3, 2004
All three sets same rig: Oktava MK-012 > Denecke PS-2 > AD-20 > JB3, about 60 ft from the Big Meadow stage

RAILROAD EARTH
rre01 «Head»
rre02 «Bird in a House»
rre03 «Seven Story Mountain»
rre04 «Mighty River»
rre05 «Long Way to Go»

DEVOTCHKA
dvk01 «The Enemy Guns»
dvk02 «Such a Lovely Thing»
dvk03 «How It Ends»
dvk04 «Danglin' Feet»

THE SLIP
slip01 «Even Rats»
slip02 «Get Me with Fuji»
slip03 «Children of December»
slip04 «Paper Birds»
""")
    c.audio(d, seq("rre{t:02}.flac", [5]) + seq("dvk{t:02}.flac", [4]) + seq("slip{t:02}.flac", [4]))
    p = c.paths(d)
    v = ("High Sierra Music Festival", "Quincy", "CA")
    c.show(d, "Railroad Earth", "2004-07-03", *v, a[:5], files=p[:5], venueAlso=["Plumas-Sierra Fairgrounds", "Big Meadow Stage"])
    c.show(d, "DeVotchKa", "2004-07-03", *v, a[5:9], files=p[5:9], venueAlso=["Plumas-Sierra Fairgrounds", "Big Meadow Stage"])
    c.show(d, "The Slip", "2004-07-03", *v, a[9:], files=p[9:], venueAlso=["Plumas-Sierra Fairgrounds", "Big Meadow Stage"])


@case("one-long-mp3-with-timings")
def _(c):
    d = "Yo La Tengo"
    s = c.text(f"{d}/YLT Maxwells Dec 8 2004.txt", """
Yo La Tengo
Maxwell's, Hoboken NJ
December 8, 2004 (2nd night of Hanukkah)

one file, sorry, never got round to splitting it. songs start at about

0:00:00 «Barnaby, Hardly Working»
0:05:12 «Little Eyes»
0:09:40 «Stockholm Syndrome»
0:12:55 «Autumn Sweater»
0:18:31 «Season of the Shark»
0:22:47 «Tom Courtenay»
0:26:20 «Blue Line Swinger»
0:36:58 «You Can Have It All»
0:42:03 «Nuclear War»
""", eol="\n")
    c.audio(d, ["YLT Maxwells Dec 8 2004.mp3"], codec="mp3", secs=clock("50:26"))
    c.show(d, "Yo La Tengo", "2004-12-08", "Maxwell's", "Hoboken", "NJ", s, check=False,
           starts=clock("0:00:00 0:05:12 0:09:40 0:12:55 0:18:31 0:22:47 0:26:20 0:36:58 0:42:03"))


@case("one-file-flac-with-cue")
def _(c):
    d = "Opeth - Tavastia 2003"
    s = c.text(f"{d}/Opeth - Tavastia 2003.cue", """
REM GENRE "Death Metal"
REM DATE 2003
REM COMMENT "ExactAudioCopy v0.95b4"
PERFORMER "Opeth"
TITLE "Tavastia, Helsinki, Finland 2003-04-11"
FILE "Opeth - Tavastia 2003.wav" WAVE
  TRACK 01 AUDIO
    TITLE "«The Drapery Falls»"
    PERFORMER "Opeth"
    INDEX 01 00:00:00
  TRACK 02 AUDIO
    TITLE "«Godhead's Lament»"
    PERFORMER "Opeth"
    INDEX 00 10:41:20
    INDEX 01 10:43:02
  TRACK 03 AUDIO
    TITLE "«White Cluster»"
    PERFORMER "Opeth"
    INDEX 01 20:35:11
  TRACK 04 AUDIO
    TITLE "«Advent»"
    PERFORMER "Opeth"
    INDEX 01 30:48:60
  TRACK 05 AUDIO
    TITLE "«A Fair Judgement»"
    PERFORMER "Opeth"
    INDEX 01 44:19:00
  TRACK 06 AUDIO
    TITLE "«Demon of the Fall»"
    PERFORMER "Opeth"
    INDEX 01 54:37:33
""")
    c.audio(d, ["Opeth - Tavastia 2003.flac"], secs=[63 * 60 + 5])
    c.text(f"{d}/Opeth - Tavastia 2003.log", """
Exact Audio Copy V0.95 beta 4

Used drive  : PLEXTOR CD-R   PX-W4012A
Read mode   : Secure with NO C2, accurate stream, disable cache

Range status and errors
Selected range
     Filename C:\\rips\\Opeth - Tavastia 2003.wav
     Range quality 99.8 %
     Copy OK
No errors occured
End of status report
""")
    c.show(d, "Opeth", "2003-04-11", "Tavastia", "Helsinki", "Finland", s, check=False,
           starts=[0, 643, 1235, 1848, 2659, 3277])


@case("one-long-file-setlist-no-times")
def _(c):
    d = "gillian_welch_2004-08-06"
    s = c.text(f"{d}/gw.txt", """
gillian welch & david rawlings
newport folk festival, fort adams state park, newport ri
aug 6 2004

mono fm broadcast > cassette > audacity. whole set in one file

«Elvis Presley Blues»
«Look at Miss Ohio»
«Wayside / Back in Time»
«Red Clay Halo»
«Caleb Meyer»
«Time (The Revelator)»
«I'll Fly Away»
""", eol="\n")
    c.audio(d, ["gillian_welch_2004-08-06.mp3"], codec="mp3", ch=1, kbps=96, secs=[2790])
    c.show(d, "Gillian Welch", "2004-08-06", "Newport Folk Festival", "Newport", "RI", s, check=False,
           venueAlso=["Fort Adams State Park"])


@case("nothing-to-go-on")
def _(c):
    d = "New Folder (3)"
    c.audio(d, seq("Track {t:02}.mp3", [11]), codec="mp3", kbps=128, title=seq("Track {t:02}", [11]), artist="Unknown Artist",
            album="Unknown Album", track=True)
    c.show(d, None, None)


@case("kexp-in-studio")
def _(c):
    d = "Built to Spill - KEXP session 5-19-2006"
    s = c.audio(d, """
01 «Goin' Against Your Mind».mp3
02 «Liar».mp3
03 interview.mp3
04 «Conventional Wisdom».mp3
05 «Carry the Zero».mp3
""", codec="mp3", artist="Built to Spill", album="Live on KEXP 90.3 Seattle", secs=clock("8:50 5:11 6:32 6:20 5:44"))
    s.insert(2, "Interview")
    c.show(d, "Built to Spill", "2006-05-19", "KEXP", "Seattle", None, s)


@case("abb-with-filler")
def _(c):
    d = "abb1971-06-27filler.shn"
    s = c.text(f"{d}/abb71-06-27.txt", """
The Allman Brothers Band
Fillmore East, New York, NY  June 27, 1971

Reel > ? > DAT > CDR > SHN

CD 1
01 «Statesboro Blues»
02 «Don't Keep Me Wonderin'»
03 «Done Somebody Wrong»
04 «One Way Out»
05 «In Memory of Elizabeth Reed»
06 «Midnight Rider»
07 «Hot 'Lanta»
CD 2
01 «Whipping Post»
02 «You Don't Love Me»

FILLER (disc 2)
The Allman Brothers Band
A&R Studios, New York, NY   August 26, 1971  (WPLJ-FM)
03 «Stand Back»
04 «Blue Sky»
05 «Dreams»
""")
    c.audio(d, seq("abb71-06-27d{d}t{t:02}.shn", [7, 5]), codec="shorten", span=(240, 1200))
    p = c.paths(d)
    c.show(d, "The Allman Brothers Band", "1971-06-27", "Fillmore East", "New York", "NY", s[:9], files=p[:9])
    c.show(d, "The Allman Brothers Band", "1971-08-26", "A&R Studios", "New York", "NY", s[9:], files=p[9:])


@case("one-more-file-than-the-list")
def _(c):
    d = "dso2003-04-26"
    s = c.text(f"{d}/dso2003-04-26.txt", """
Dark Star Orchestra
April 26, 2003
The Norva
Norfolk, Virginia

(show recreated: they never said, they did an elective set list)

Milab vm44 links > mp2 > lucid 9624 > pcm-m1

First Set:
«Feel Like a Stranger»
«Candyman»
«Mama Tried» >
«Big River»
«Althea»
«Lazy Lightning» >
«Supplication»
«Don't Ease Me In»

Second Set:
«Shakedown Street»
«Estimated Prophet» >
«He's Gone» >
«Drums» >
«Space» >
«Morning Dew»
«Around and Around»

Encore:
«Brokedown Palace»
""")
    c.audio(d, seq("dso2003-04-26d{d}t{t:02}.flac", [9, 8]),
            secs=clock("0:38 7:40 7:11 2:50 6:02 8:30 3:20 6:10 4:44 13:20 11:01 14:15 9:50 7:07 11:49 7:30 6:21"))
    # 17 files, 16 songs: the 38-second opener is crowd noise, so everything moves by one.
    c.show(d, "Dark Star Orchestra", "2003-04-26", "The Norva", "Norfolk", "VA", [None] + s)


@case("year-month-nesting")
def _(c):
    s = {}
    for path, body, n, day, venue, city, st in [
        ("Grateful Dead/1985/03 March/28", """
Grateful Dead - Nassau Veterans Memorial Coliseum, Uniondale, NY - Thursday 3/28/85
SBD > C > D
1: «Alabama Getaway» 2: «Greatest Story Ever Told» 3: «They Love Each Other» 4: «Little Red Rooster» 5: «Bird Song» 6: «Looks Like Rain» 7: «Deal»
""", 7, "1985-03-28", "Nassau Veterans Memorial Coliseum", "Uniondale", "NY"),
        ("Grateful Dead/1985/03 March/31", """
Grateful Dead - Cumberland County Civic Center, Portland, ME - Sunday 3/31/85
AUD FOB Nak 300s > D5 > ? > CD
1: «Hell in a Bucket» 2: «Sugaree» 3: «C.C. Rider» 4: «Cumberland Blues» 5: «Cassidy» 6: «Tennessee Jed» 7: «Let It Grow» 8: «Might as Well»
""", 8, "1985-03-31", "Cumberland County Civic Center", "Portland", "ME"),
        ("Grateful Dead/1985/11 November/21", """
Grateful Dead - Henry J. Kaiser Convention Center, Oakland, CA - Thursday 11/21/85
SBD > PCM > DAT > CD
1: «Touch of Grey» 2: «Walkin' Blues» 3: «Peggy-O» 4: «Beat It On Down the Line» 5: «Ramble On Rose» 6: «The Music Never Stopped»
""", 6, "1985-11-21", "Henry J. Kaiser Convention Center", "Oakland", "CA")]:
        t = c.text(f"{path}/setlist.txt", body)
        c.audio(path, seq("{t:02}.flac", [n]))
        c.show(path, "Grateful Dead", day, venue, city, st, t)


@case("text-file-from-another-show")
def _(c):
    d = "Phil Lesh & Friends/2000-07-13 PNC Bank Arts Center, Holmdel NJ"
    s = c.audio(d, """
phil2000-07-13d1t01 «Shakedown Street».flac
phil2000-07-13d1t02 «Bird Song».flac
phil2000-07-13d1t03 «Tennessee Jed».flac
phil2000-07-13d1t04 «Mountain Jam».flac
phil2000-07-13d2t01 «Viola Lee Blues».flac
phil2000-07-13d2t02 «Dark Star».flac
phil2000-07-13d2t03 «Unbroken Chain».flac
phil2000-07-13d2t04 «Not Fade Away».flac
""", span=(400, 1300))
    c.text(f"{d}/phil1999-11-05.txt", """
Phil Lesh & Friends
Kaiser Auditorium, Oakland
11/5/99

d1
1 Box of Rain
2 Friend of the Devil
3 St. Stephen
4 The Eleven
d2
1 Uncle John's Band
2 Morning Dew
3 Saint of Circumstance
""")
    c.show(d, "Phil Lesh & Friends", "2000-07-13", "PNC Bank Arts Center", "Holmdel", "NJ", s)


@case("dump-of-loose-files-several-shows")
def _(c):
    s = c.audio("", """
kt1998-05-02 t1 «Smokin' at Windows».mp3
kt1998-05-02 t2 «No Idea».mp3
kt1998-05-02 t3 «Prom Night».mp3
kt1998-05-02 t4 «Peace on Earth».mp3
galactic 4-29-99 tipitinas 01 «Go Go».mp3
galactic 4-29-99 tipitinas 02 «Crazyhorse Mongoose».mp3
galactic 4-29-99 tipitinas 03 «Baker's Dozen».mp3
galactic 4-29-99 tipitinas 04 «Something's Wrong with This Picture».mp3
galactic 4-29-99 tipitinas 05 «Church».mp3
""", codec="mp3", kbps=128)
    p = c.paths("")
    # "kt" is not a known band code and nothing spells it out.
    c.show("", None, "1998-05-02", None, None, None, s[:4], files=p[:4])
    c.show("", "Galactic", "1999-04-29", "Tipitina's", None, None, s[4:], files=p[4:], cityAlso=["New Orleans"])


@case("doc-watson-merlefest-html-saved")
def _(c):
    d = "Doc Watson - MerleFest 1996"
    s = c.text(f"{d}/index.html", """
<HTML><HEAD><TITLE>Doc's trade list - setlist page</TITLE></HEAD>
<BODY BGCOLOR="#FFFFCC">
<H2>Doc Watson &amp; Jack Lawrence</H2>
<B>MerleFest, Watson Stage, Wilkes Community College, Wilkesboro, NC</B><BR>
<I>April 27, 1996</I><P>
<TABLE BORDER=1>
<TR><TD>1</TD><TD>«Way Downtown»</TD><TD>3:04</TD></TR>
<TR><TD>2</TD><TD>«Shady Grove»</TD><TD>3:22</TD></TR>
<TR><TD>3</TD><TD>«Tennessee Stud»</TD><TD>4:10</TD></TR>
<TR><TD>4</TD><TD>«Deep River Blues»</TD><TD>3:31</TD></TR>
<TR><TD>5</TD><TD>«Black Mountain Rag»</TD><TD>2:19</TD></TR>
<TR><TD>6</TD><TD>«Windy &amp; Warm|Windy & Warm»</TD><TD>3:40</TD></TR>
<TR><TD>7</TD><TD>«Walk On Boy»</TD><TD>3:55</TD></TR>
</TABLE>
<P>Quality: A- &nbsp; Source: aud DAT &nbsp; <A HREF="list.html">back to the list</A>
</BODY></HTML>
""")
    c.audio(d, seq("AudioTrack {t:02}.wav", [7]), codec="wav", secs=clock("3:04 3:22 4:10 3:31 2:19 3:40 3:55"))
    c.show(d, "Doc Watson", "1996-04-27", "MerleFest", "Wilkesboro", "NC", s, venueAlso=["Wilkes Community College"])


@case("fugazi-plain-names-in-one-line-folder")
def _(c):
    d = "FUGAZI 25 sept 1999 Hoboken NJ Stevens Tech"
    s = c.audio(d, """
fugazi_a1_«Break».mp3
fugazi_a2_«Place Position».mp3
fugazi_a3_«Bed for the Scraping».mp3
fugazi_a4_«Recap Modotti».mp3
fugazi_a5_«Facet Squared».mp3
fugazi_a6_«Reclamation».mp3
fugazi_a7_«Sieve-Fisted Find».mp3
fugazi_b1_«Five Corporations».mp3
fugazi_b2_«Waiting Room».mp3
fugazi_b3_«Margin Walker».mp3
fugazi_b4_«Suggestion».mp3
fugazi_b5_«Shut the Door».mp3
""", codec="mp3", kbps=192, span=(120, 400))
    c.show(d, "Fugazi", "1999-09-25", "Stevens Tech", "Hoboken", "NJ", s)
