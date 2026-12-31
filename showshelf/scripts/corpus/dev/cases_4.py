import json

from kit import case, clock, seq


@case("drag-duplicates-inside-one-folder")
def _(c):
    d = "The Black Keys 2004-11-05 Beachland Ballroom Cleveland OH"
    t = ["The Moan", "10am Automatic", "Thickfreakness", "Set You Free", "Have Love Will Travel", "Busted", "No Trust",
         "I'll Be Your Man"]
    names = [f"{i:02} {x}.mp3" for i, x in enumerate(t, 1)]
    c.audio(d, names, codec="mp3", title=t, artist="The Black Keys", track=True, span=(140, 300))
    old = [f for f in c.files if f.get("audio")]
    for i in (2, 5):
        f = json.loads(json.dumps(old[i]))
        f["path"] = f["path"].replace(".mp3", " (1).mp3")
        c.files.append(f)
    # Eight songs; the two "(1)" files are the same audio downloaded twice.
    c.show(d, "The Black Keys", "2004-11-05", "Beachland Ballroom", "Cleveland", "OH", t, check=False,
           repeatedFiles=[f"{d}/03 Thickfreakness (1).mp3", f"{d}/06 Busted (1).mp3"])


@case("two-tracks-missing-numbers-tell")
def _(c):
    d = "sts9_or_not/kvhw1998-09-05"
    c.text(f"{d}/kvhw1998-09-05.txt", """
KVHW (Kimock Vega Hertz White)
September 5, 1998
Fox Theatre, Boulder, Colorado

d1t01 High and Lonesome
d1t02 You're the One
d1t03 5 Before Funk
d1t04 Point of No Return
d1t05 Tangled Hangers
d2t01 Thing's Gonna Change
d2t02 It Takes a Lot to Laugh, It Takes a Train to Cry
d2t03 Many Rivers to Cross
d2t04 Why Can't We All Just Samba
d2t05 A New Africa

schoeps mk4 > nbox > aes > m1
""")
    c.audio(d, "kvhw1998-09-05d1t01.flac\nkvhw1998-09-05d1t02.flac\nkvhw1998-09-05d1t04.flac\nkvhw1998-09-05d1t05.flac\n"
               "kvhw1998-09-05d2t01.flac\nkvhw1998-09-05d2t02.flac\nkvhw1998-09-05d2t03.flac\nkvhw1998-09-05d2t05.flac",
            span=(400, 1100))
    c.show(d, "KVHW", "1998-09-05", "Fox Theatre", "Boulder", "CO",
           ["High and Lonesome", "You're the One", "Point of No Return", "Tangled Hangers", "Thing's Gonna Change",
            "It Takes a Lot to Laugh, It Takes a Train to Cry", "Many Rivers to Cross", "A New Africa"])


@case("whole-show-again-as-one-mp3")
def _(c):
    a = "Drive/Iron & Wine 2005-03-19/flac"
    s = c.text("Drive/Iron & Wine 2005-03-19/iw.txt", """
Iron & Wine
19 March 2005
Schubas, Chicago, IL
DPA 4061 > MMA6000 > H120

1. «Jezebel» 5:01
2. «Woman King» 4:22
3. «Sodom, South Georgia» 5:10
4. «Naked as We Came» 2:38
5. «Upward Over the Mountain» 6:20
6. «Cinder and Smoke» 5:44
7. «The Trapeze Swinger» 9:32

flac folder = tracked; the big mp3 is for my phone, same recording
""", eol="\n")
    k = clock("5:01 4:22 5:10 2:38 6:20 5:44 9:32")
    c.audio(a, seq("iw2005-03-19t{t:02}.flac", [7]), secs=k)
    c.audio("Drive/Iron & Wine 2005-03-19", ["iw schubas whole show.mp3"], codec="mp3", kbps=192, secs=[sum(k)])
    v = ("Iron & Wine", "2005-03-19", "Schubas", "Chicago", "IL")
    c.show(a, *v, s)
    c.show("Drive/Iron & Wine 2005-03-19", *v, s, dup=a, check=False)


@case("one-tapers-masters-by-year")
def _(c):
    root = "my masters/2011/"
    for sub, body, band, day, v, city, st, n in [
        ("110304", """
3/4/11 Trampled by Turtles - First Ave, Minneapolis MN - mk41 > r44
«Wait So Long», «Codeine», «Bloodshot Eyes», «Help You», «New Orleans», «Victory», «Alone»
""", "Trampled by Turtles", "2011-03-04", "First Avenue", "Minneapolis", "MN", 7),
        ("110618", """
6/18/11 Pert Near Sandstone - Blue Ox?? (no, the Cabooze), Minneapolis MN - mk4 > r44, rain
«Solid Gone»  «Ships of Heaven»  «I Am the Rake»  «Paradise Hop»  «Save Me»
""", "Pert Near Sandstone", "2011-06-18", "The Cabooze", "Minneapolis", "MN", 5),
        ("111112", """
11/12/11 Charlie Parr - Turf Club, St Paul MN - mk4 > r44
«Cheap Wine»  «1922»  «Jubilee»  «God Moves on the Water»  «Over the Red Cedar»  «Ain't No Grave»
""", "Charlie Parr", "2011-11-12", "Turf Club", "St. Paul", "MN", 6)]:
        d = root + sub
        s = c.text(f"{d}/{sub}.txt", body, eol="\n")
        c.audio(d, seq(sub + "_{t:02}.flac", [n]), rate=48000, bits=24)
        c.show(d, band, day, v, city, st, s)


@case("furthur-spelled-further")
def _(c):
    d = "further2010-02-24 (Further, NYC)"
    s = c.text(f"{d}/further2010-02-24.txt", """
Further (Phil & Bob)
Radio City Music Hall, New York NY
February 24 2010

d1: «Jack Straw», «Sugaree», «Black-Throated Wind», «Brown-Eyed Women», «Colors of the Rain», «Cumberland Blues»
d2: «Shakedown Street» > «Viola Lee Blues» > «New Speedway Boogie» > «The Other One» > «Morning Dew»
d3: «Uncle John's Band», e: «Touch of Grey»
""")
    c.audio(d, seq("further2010-02-24d{d}t{t:02}.flac", [6, 5, 2]), span=(380, 1100))
    c.show(d, "Furthur", "2010-02-24", "Radio City Music Hall", "New York", "NY", s)


@case("opener-in-artist-tag")
def _(c):
    d = "2017-09-29 Jason Isbell and the 400 Unit, Red Rocks Amphitheatre, Morrison, CO"
    s = c.audio(d, """
01 «Anxiety».flac
02 «Hope the High Road».flac
03 «24 Frames».flac
04 «Something More Than Free».flac
05 «Tupelo».flac
06 «Decoration Day».flac
07 «Last of My Kind».flac
08 «Cumberland Gap».flac
09 «Cover Me Up».flac
10 «If We Were Vampires».flac
""", artist="Amanda Shires", album="2017-09-29 Red Rocks", comment="forgot to change the artist after tracking the opener")
    c.show(d, "Jason Isbell and the 400 Unit", "2017-09-29", "Red Rocks Amphitheatre", "Morrison", "CO", s)


@case("setlist-lives-in-the-comment-tag")
def _(c):
    d = "sam bush"
    c.audio(d, ["sbb2004-06-18 part 1.mp3", "sbb2004-06-18 part 2.mp3", "sbb2004-06-18 part 3.mp3", "sbb2004-06-18 part 4.mp3"],
            codec="mp3", artist="Sam Bush Band", track=True, secs=clock("6:10 7:33 5:02 12:20"),
            comment="Telluride Bluegrass Festival, Telluride CO, June 18, 2004. 1. Bringing in the Georgia Mail "
                    "2. Laps in Seven 3. Same Ol' River 4. Crooked Smile")
    c.show(d, "Sam Bush Band", "2004-06-18", "Telluride Bluegrass Festival", "Telluride", "CO",
           ["Bringing in the Georgia Mail", "Laps in Seven", "Same Ol' River", "Crooked Smile"], bandAlso=["Sam Bush"])


@case("venue-and-location-tags-used-properly")
def _(c):
    d = "FLAC/Sun Ra Arkestra/1978-11-22"
    t = ["Unidentified Improvisation", "Lights on a Satellite", "Love in Outer Space", "Angels and Demons at Play",
         "Watusi", "Space Is the Place", "We Travel the Spaceways"]
    c.audio(d, [f"{i:02}.flac" for i in range(1, 8)], title=t, artist="Sun Ra", albumArtist="Sun Ra Arkestra",
            album="Jazz Workshop", date="1978-11-22", venue="Jazz Workshop", location="Boston, Massachusetts", track=True,
            other={"SOURCE": "WBUR-FM", "GENRE": "Jazz"}, span=(220, 900))
    c.show(d, "Sun Ra Arkestra", "1978-11-22", "Jazz Workshop", "Boston", "MA", t, bandAlso=["Sun Ra"])


@case("embedded-cue-in-flac")
def _(c):
    d = "Mastodon"
    s = ["Iron Tusk", "March of the Fire Ants", "Where Strides the Behemoth", "Blood and Thunder", "Mother Puncher", "Megalodon"]
    st = [0, 190, 460, 640, 871, 1100]
    cue = ['PERFORMER "Mastodon"', 'TITLE "CBGB, New York 2004-06-25"', 'FILE "mastodon cbgb.flac" WAVE']
    for i, (x, k) in enumerate(zip(s, st), 1):
        cue += [f"  TRACK {i:02} AUDIO", f'    TITLE "{x}"', f"    INDEX 01 {k // 60:02}:{k % 60:02}:00"]
    c.audio(d, ["mastodon cbgb.flac"], secs=[1395], artist="Mastodon", cueSheet="\r\n".join(cue))
    c.show(d, "Mastodon", "2004-06-25", "CBGB", "New York", "NY", s, check=False, starts=st)


@case("bluegrass-festival-day-folders")
def _(c):
    root = "Grey Fox 2009"
    c.text(f"{root}/README.txt", """
GREY FOX BLUEGRASS FESTIVAL - Walsh Farm, Oak Hill, New York
July 16-19, 2009
All from my chair, 20 rows back, main stage. Oktavamod MK012 > R-09HR.
Setlists on the files as best I could.
""")
    v = ("Grey Fox Bluegrass Festival", "Oak Hill", "NY")
    for sub, band, day, names in [
        ("Fri 7-17/Del McCoury Band", "The Del McCoury Band", "2009-07-17", """
1 «Nashville Cats».mp3
2 «1952 Vincent Black Lightning».mp3
3 «All Aboard».mp3
4 «High on a Mountain».mp3
5 «The Cold Hard Facts».mp3"""),
        ("Fri 7-17/The Steeldrivers", "The SteelDrivers", "2009-07-17", """
1 «Blue Side of the Mountain».mp3
2 «Midnight Train to Memphis».mp3
3 «If It Hadn't Been for Love».mp3
4 «Ghosts of Mississippi».mp3"""),
        ("Sat 7-18/Dry Branch Fire Squad", "Dry Branch Fire Squad", "2009-07-18", """
1 «Memories That Bless and Burn».mp3
2 «Someone Play Dixie for Me».mp3
3 «Aragon Mill».mp3""")]:
        d = f"{root}/{sub}"
        s = c.audio(d, names, codec="mp3", kbps=256, span=(150, 330))
        c.show(d, band, day, *v, s, venueAlso=["Walsh Farm"])


@case("dylan-1966-bootleg-title")
def _(c):
    d = "Dylan/1966/GUITARS KISSING (Manchester)"
    s = c.text(f"{d}/liner.txt", """
BOB DYLAN & THE HAWKS
Free Trade Hall, Manchester, England, 17 May 1966

electric half only

1. «Tell Me, Momma»
2. «I Don't Believe You (She Acts Like We Never Have Met)»
3. «Baby, Let Me Follow You Down»
4. «Just Like Tom Thumb's Blues»
5. «Leopard-Skin Pill-Box Hat»
6. «One Too Many Mornings»
7. «Ballad of a Thin Man»
8. «Like a Rolling Stone»
""")
    c.audio(d, seq("gk{t:02}.wv", [8]), codec="wavpack")
    c.show(d, "Bob Dylan", "1966-05-17", "Free Trade Hall", "Manchester", "England", s,
           bandAlso=["Bob Dylan & The Hawks", "Bob Dylan and The Band"])


@case("text-folder-with-no-audio-beside-a-show")
def _(c):
    c.text("Trades out/labels/hendrix 5-10-68.txt", """
Jimi Hendrix Experience, Fillmore East, NYC, 5/10/68
Lover Man / Fire / Foxey Lady / Red House / Purple Haze
""")
    d = "Trades in/Frank Zappa 1978-10-31 The Palladium NYC"
    s = c.audio(d, """
fz78-10-31 101 «Dancin' Fool».flac
fz78-10-31 102 «Easy Meat».flac
fz78-10-31 103 «Keep It Greasy».flac
fz78-10-31 104 «Village of the Sun».flac
fz78-10-31 105 «The Meek Shall Inherit Nothing».flac
fz78-10-31 201 «City of Tiny Lites».flac
fz78-10-31 202 «Pound for a Brown».flac
fz78-10-31 203 «Bobby Brown Goes Down».flac
fz78-10-31 204 «Conehead».flac
fz78-10-31 205 «Black Napkins».flac
""")
    c.show(d, "Frank Zappa", "1978-10-31", "The Palladium", "New York", "NY", s)


@case("donna-the-buffalo-wrong-band-code-on-folder")
def _(c):
    d = "ds2003-11-08.flac16"
    s = c.text(f"{d}/ds2003-11-08.txt", """
Donna the Buffalo
Iron Horse Music Hall
Northampton, MA
2003-11-08

Lineage: AKG c480b/ck63 (PAS, 7ft) > Aeta PSP-2 > SBM-1 > Tascam DA-P1 @ 44.1
Transfer: Tascam DA-20mkII > Lynx L22 > Samplitude 7.0 (normalize, fades) > CDWave > FLAC Frontend
Recorded by J. Penhallow. Transferred by Mrs. Penhallow, who does it better.

Set 1:
01. «Positive Friction»
02. «Locket and Key»
03. «Family Picture»
04. «Tides of Time»
05. «Conscious Evolution»
06. «No Place Like the Right Time»

Set 2:
07. «Living in Babylon»
08. «In Another World»
09. «Riddle of the Universe»
10. «Mystic Water»
11. «Forty Days and Forty Nights»

Encore:
12. «Funky Side»

Please support the band! www.donnathebuffalo example site
""")
    c.audio(d, seq("dtb2003-11-08t{t:02}.flac", [12]))
    c.sums(d, "dtb2003-11-08.ffp")
    c.show(d, "Donna the Buffalo", "2003-11-08", "Iron Horse Music Hall", "Northampton", "MA", s)


@case("warren-haynes-acoustic-set-at-a-benefit")
def _(c):
    d = "XmasJam04"
    s = c.text(f"{d}/xmas jam '04.txt", """
Warren Haynes Presents: The 16th Annual Christmas Jam
Asheville Civic Center, Asheville NC
December 18th, 2004

this is only the Warren Haynes solo acoustic set

«Beautifully Broken»
«One»
«Lucky»
«To Lay Me Down»
«Soulshine»
""", eol="\n")
    c.audio(d, seq("wh-xmas04-{t}.flac", [5]), span=(270, 460))
    c.show(d, "Warren Haynes", "2004-12-18", "Asheville Civic Center", "Asheville", "NC", s, venueAlso=["Christmas Jam"])


@case("weekday-and-ordinal-european-taper")
def _(c):
    d = "nick cave - vega cph"
    s = c.text(f"{d}/nc copenhagen.txt", """
Nick Cave & The Bad Seeds
Store Vega, København, Danmark
torsdag d. 7. juni 2001

mikrofoner: OKM II rock studio -> TCD-D100

1.  «The Mercy Seat»
2.  «Oh My Lord»
3.  «Lime-Tree Arbour»
4.  «As I Sat Sadly by Her Side»
5.  «Red Right Hand»
6.  «Papa Won't Leave You, Henry»
7.  «God Is in the House»
8.  «Hallelujah»
9.  «Saint Huck»
10. «Into My Arms»
""", enc="latin-1")
    c.audio(d, seq("nc_cph_{t:02}.mp3", [10]), codec="mp3", kbps=192)
    c.show(d, "Nick Cave & the Bad Seeds", "2001-06-07", "Store Vega", "Copenhagen", "Denmark", s, venueAlso=["Vega"])


@case("setlist-in-three-columns")
def _(c):
    d = "deathcab 20051027"
    c.text(f"{d}/dcfc.txt", """
DEATH CAB FOR CUTIE              Orpheum Theatre                Boston MA
October 27, 2005                 AUD / T2 "church audio" mics    12 songs

01 Marching Bands of Manhattan   05 Photobooth                  09 The Sound of Settling
02 The New Year                  06 Soul Meets Body             10 Expo '86
03 We Laugh Indoors              07 I Will Follow You into the Dark  11 Tiny Vessels
04 Title and Registration        08 Crooked Teeth               12 Transatlanticism
""", eol="\n")
    c.audio(d, seq("dcfc{t:02}.flac", [12]), span=(170, 520))
    c.show(d, "Death Cab for Cutie", "2005-10-27", "Orpheum Theatre", "Boston", "MA",
           ["Marching Bands of Manhattan", "The New Year", "We Laugh Indoors", "Title and Registration", "Photobooth",
            "Soul Meets Body", "I Will Follow You into the Dark", "Crooked Teeth", "The Sound of Settling", "Expo '86",
            "Tiny Vessels", "Transatlanticism"])


@case("eac-log-and-cue-per-cd")
def _(c):
    d = "Yes 1977-11-17 (3rd gen)"
    a = c.text(f"{d}/YES_D1.cue", """
PERFORMER "Yes"
TITLE "Sportpaleis Ahoy, Rotterdam 17 Nov 1977 D1"
FILE "Track01.wav" WAVE
  TRACK 01 AUDIO
    TITLE "«Parallels»"
    INDEX 01 00:00:00
FILE "Track02.wav" WAVE
  TRACK 02 AUDIO
    TITLE "«I've Seen All Good People»"
    INDEX 01 00:00:00
FILE "Track03.wav" WAVE
  TRACK 03 AUDIO
    TITLE "«Close to the Edge»"
    INDEX 01 00:00:00
FILE "Track04.wav" WAVE
  TRACK 04 AUDIO
    TITLE "«Wonderous Stories»"
    INDEX 01 00:00:00
""")
    b = c.text(f"{d}/YES_D2.cue", """
PERFORMER "Yes"
TITLE "Sportpaleis Ahoy, Rotterdam 17 Nov 1977 D2"
FILE "Track01.wav" WAVE
  TRACK 01 AUDIO
    TITLE "«Turn of the Century»"
    INDEX 01 00:00:00
FILE "Track02.wav" WAVE
  TRACK 02 AUDIO
    TITLE "«And You and I»"
    INDEX 01 00:00:00
FILE "Track03.wav" WAVE
  TRACK 03 AUDIO
    TITLE "«Going for the One»"
    INDEX 01 00:00:00
FILE "Track04.wav" WAVE
  TRACK 04 AUDIO
    TITLE "«Awaken»"
    INDEX 01 00:00:00
FILE "Track05.wav" WAVE
  TRACK 05 AUDIO
    TITLE "«Roundabout»"
    INDEX 01 00:00:00
""")
    c.audio(f"{d}/D1", seq("Track{t:02}.flac", [4]), span=(300, 1150))
    c.audio(f"{d}/D2", seq("Track{t:02}.flac", [5]), span=(300, 1000))
    c.show([f"{d}/D1", f"{d}/D2"], "Yes", "1977-11-17", "Sportpaleis Ahoy", "Rotterdam", "Netherlands", a + b,
           venueAlso=["Ahoy"])


@case("hyphenated-everything-mp3-scene-style")
def _(c):
    d = "Queens_Of_The_Stone_Age-Live_At_Rock_Im_Park_Nuernberg_GER-FM-06-08-2003-BIER"
    s = c.audio(d, """
01-queens_of_the_stone_age-«feel_good_hit_of_the_summer|Feel Good Hit of the Summer»-bier.mp3
02-queens_of_the_stone_age-«first_it_giveth|First It Giveth»-bier.mp3
03-queens_of_the_stone_age-«monsters_in_the_parasol|Monsters in the Parasol»-bier.mp3
04-queens_of_the_stone_age-«do_it_again|Do It Again»-bier.mp3
05-queens_of_the_stone_age-«go_with_the_flow|Go with the Flow»-bier.mp3
06-queens_of_the_stone_age-«no_one_knows|No One Knows»-bier.mp3
07-queens_of_the_stone_age-«a_song_for_the_deaf|A Song for the Deaf»-bier.mp3
08-queens_of_the_stone_age-«you_cant_quit_me_baby|You Can't Quit Me Baby»-bier.mp3
""", codec="mp3", artist="Queens Of The Stone Age", track=True, date="2003", other={"GENRE": "Stoner Metal"},
                comment="ripped from Bayern 3")
    c.text(f"{d}/00-queens_of_the_stone_age-live_at_rock_im_park-fm-2003-bier.nfo", """
.: BIER presents :.

artist ..... Queens Of The Stone Age
title ...... Live At Rock Im Park
rec.date ... Sunday 08.06.2003
aired ...... 14.06.2003 on Bayern 3
tracks ..... 8
prost!
""", enc="cp437")
    c.show(d, "Queens of the Stone Age", "2003-06-08", "Rock im Park", "Nürnberg", "Germany", s,
           cityAlso=["Nuremberg"])


@case("levon-ramble-home-studio")
def _(c):
    d = "Levon Helm Band - Midnight Ramble - 01-28-06 - Woodstock, NY"
    s = c.text(f"{d}/ramble.txt", """
The Levon Helm Band, Midnight Ramble
Levon Helm Studios (the barn), Woodstock, New York
January 28, 2006
House desk > HD24 > stereo mixdown, given to me by a friend of a friend. DO NOT POST ANYWHERE

01 «The Shape I'm In»
02 «Ophelia»
03 «Deep Elem Blues»
04 «Long Black Veil»
05 «Got Me a Woman»
06 «Rag Mama Rag»
07 «Across the Great Divide»
08 «Blind Child»
09 «Chest Fever»
10 «The Weight»
""")
    c.audio(d, seq("ramble_{t:02}.aif", [10]), codec="aiff")
    c.show(d, "Levon Helm Band", "2006-01-28", "Levon Helm Studios", "Woodstock", "NY", s)


@case("bjork-no-accents-tags-with")
def _(c):
    d = "Bjork_Cologne_1998"
    t = ["Hunter", "Come to Me", "All Neon Like", "You've Been Flirting Again", "Isobel", "Immature", "Jóga", "5 Years",
         "Bachelorette", "Pluto", "Play Dead"]
    c.audio(d, seq("bjork{t:02}.m4a", [11]), codec="aac", kbps=160, title=t, artist="Björk", track=True, date="1998",
            album="E-Werk, Köln 1998-06-19")
    c.show(d, "Björk", "1998-06-19", "E-Werk", "Köln", None, t, cityAlso=["Cologne"])


@case("goose-comma-setlist-with-footnotes")
def _(c):
    d = "goose2019-11-22"
    s = c.text(f"{d}/setlist & notes.txt", """
Goose | Nov 22 2019 | Fairfield Theatre Company (The Warehouse) | Fairfield, CT

SET ONE:
«So Ready» (1), «All I Need», «Flodown» > «Jive I» (2) > «Jive Lee», «Turned Clouds»
SET TWO:
«Rockdale» (3), «Creatures» > «Time to Flee», «Tumble» -> «Arcadia»
ENCORE:
«White Lights»

(1) unfinished
(2) first time played in a year or so
(3) with half the guitar solo missing, my battery door popped open
""", eol="\n")
    c.audio(d, seq("goose2019-11-22_{t:02}.flac", [12]), rate=48000, bits=24, span=(300, 1300))
    c.show(d, "Goose", "2019-11-22", "Fairfield Theatre Company", "Fairfield", "CT", s,
           venueAlso=["The Warehouse", "The Warehouse at FTC"])


@case("only-dates-under-a-band-folder")
def _(c):
    root = "Ryan Adams"
    for day, n, body, v, city, st in [
        ("2000-10-06", 5, "Exit/In, Nashville, TN\n1 «Oh My Sweet Carolina»\n2 «My Winding Wheel»\n3 «Come Pick Me Up»\n"
                          "4 «Amy»\n5 «To Be Young (Is to Be Sad, Is to Be High)»", "Exit/In", "Nashville", "TN"),
        ("2005-07-29", 6, "Mountain Park Amphitheater?? unsure. Definitely Denver though\n1 «A Kiss Before I Go»\n"
                          "2 «Cold Roses»\n3 «Magnolia Mountain»\n4 «Easy Plateau»\n5 «Let It Ride»\n6 «Peaceful Valley»",
         None, "Denver", None)]:
        d = f"{root}/{day}"
        s = c.text(f"{d}/{day}.txt", body, eol="\n")
        c.audio(d, seq("{t}.flac", [n]))
        c.show(d, "Ryan Adams", day, v, city, st, s)


@case("hopeless-camcorder-names")
def _(c):
    d = "SD card dump 3"
    c.audio(d, ["REC_0007.wav", "REC_0008.wav", "REC_0011.wav"], codec="wav", ch=1, span=(40, 2400))
    c.junk(f"{d}/.Trashes/501", f"{d}/IMG_0231.JPG")
    c.show(d, None, None)


@case("tapers-name-first-line-not-the-band")
def _(c):
    d = "wt010630"
    s = c.text(f"{d}/wt010630.txt", """
A Barefoot Vern Production
=====================================
Performer:   Wilco... just kidding: Mike Watt + the Pair of Pliers
Venue:       The Casbah
City:        San Diego, California
Date:        06/30/01
Gear:        Sound Pro SP-CMC-8 > SP-SPSB-1 > Sharp MD-MS702
=====================================
1.. «Big Train»
2.. «Against the 70's»
3.. «Piss-Bottle Man»
4.. «Drove Up from Pedro»
5.. «The Red and the Black»
6.. «Walking the Cow»
""")
    c.audio(d, seq("wt{t}.mp3", [6]), codec="mp3", kbps=160, span=(130, 350))
    c.show(d, "Mike Watt + the Pair of Pliers", "2001-06-30", "The Casbah", "San Diego", "CA", s, bandAlso=["Mike Watt"])


@case("official-download-full-tags")
def _(c):
    d = "Downloads/umphreys mcgee 2015-08-22 (24bit)"
    t = ["Bad Friday", "The Triple Wide", "Comma Later", "Resolution", "Puppet String", "Booth Love", "Wife Soup", "All in Time"]
    c.audio(d, [f"um150822d1_{i:02}_{x.replace(' ', '_')}.flac" for i, x in enumerate(t, 1)], bits=24, rate=48000, title=t,
            artist="Umphrey's McGee", album="2015-08-22 Red Hat Amphitheater, Raleigh, NC", track=True, trackTotal=8, disc=1,
            discTotal=1, date="2015-08-22", pic=True, other={"COPYRIGHT": "2015 Umphrey's McGee", "GENRE": "Rock"},
            span=(280, 1100))
    c.junk(f"{d}/folder.jpg", f"{d}/booklet.pdf")
    c.show(d, "Umphrey's McGee", "2015-08-22", "Red Hat Amphitheater", "Raleigh", "NC", t)


@case("studio-album-only")
def _(c):
    d = "Lucero - That Much Further West"
    t = ["That Much Further West", "Mine Tonight", "Sad and Lonely", "Tonight Ain't Gonna Be Good", "Hate and Jealousy",
         "When You Decided to Leave", "Across the River", "Joining the Army"]
    c.audio(d, [f"{i:02} - {x}.flac" for i, x in enumerate(t, 1)], title=t, artist="Lucero", album="That Much Further West",
            date="2003", track=True, pic=True, other={"LABEL": "Tiger Style"}, span=(170, 330))
    c.text(f"{d}/Lucero - That Much Further West.log", """
Exact Audio Copy V0.99 prebeta 5 from 4. May 2009

EAC extraction logfile from 2. February 2010, 21:14

Lucero / That Much Further West

Track  1
     Filename D:\\Rips\\01 - That Much Further West.wav
     Accurately ripped (confidence 3)
     Copy OK
All tracks accurately ripped
""", enc="utf-16")
    c.loose(*c.paths(d))


@case("townes-bootleg-title-and-dotted-date")
def _(c):
    d = "Townes Van Zandt/Old Quarter bootleg - 7.7.73 Houston TX"
    s = c.audio(d, """
01-«Pancho & Lefty».flac
02-«Mr. Mudd & Mr. Gold».flac
03-«Two Girls».flac
04-«Fraternity Blues».flac
05-«If I Needed You».flac
06-«White Freightliner Blues».flac
07-«To Live Is to Fly».flac
08-«Rex's Blues».flac
09-«Tecumseh Valley».flac
""", artist="Townes Van Zandt", span=(140, 300))
    c.show(d, "Townes Van Zandt", "1973-07-07", "Old Quarter", "Houston", "TX", s)


@case("same-date-two-bands-shared-text")
def _(c):
    d = "19990730 Horde"
    s = c.text(f"{d}/both.txt", """
July 30, 1999 - Horning's Hideout, North Plains, Oregon

Disc 1: Zero
1 «Chance in a Million»
2 «Catalina»
3 «Gregg's Eggs»
4 «Baby Baby»

Disc 2: Garaj Mahal? no, New Monsoon? -- it's LITTLE WOMEN
1 «Bird of Paradise»
2 «Highway Song»
3 «Pretty Wings»

tape traded with somebody whose handwriting is awful
""", eol="\n")
    c.audio(f"{d}/1", seq("{t}.shn", [4]), codec="shorten", span=(400, 900))
    c.audio(f"{d}/2", seq("{t}.shn", [3]), codec="shorten", span=(400, 900))
    v = ("1999-07-30", "Horning's Hideout", "North Plains", "OR")
    c.show(f"{d}/1", "Zero", *v, s[:4])
    c.show(f"{d}/2", "Little Women", *v, s[4:])


@case("greek-iso-text")
def _(c):
    d = "calexico-gagarin"
    s = c.text(f"{d}/info_gr.txt", """
CALEXICO
Gagarin 205, Αθήνα
Σάββατο 25 Νοεμβρίου 2006

ηχογράφηση από το κοινό

01. «Convict Pool»
02. «Across the Wire»
03. «Quattro (World Drifts In)»
04. «Not Even Stevie Nicks...»
05. «Alone Again Or»
06. «Crystal Frontier»
07. «Guero Canelo»
""", enc="iso8859-7")
    c.audio(d, seq("clx{t:02}.flac", [7]))
    c.show(d, "Calexico", "2006-11-25", "Gagarin 205", "Athens", "Greece", s, cityAlso=["Αθήνα"], regionAlso=["Ελλάδα"])


@case("gd-spring-tour-boxes")
def _(c):
    root = "GD Spring 77 (from Ray)"
    for sub, body, day, v, city, st, n in [
        ("box1/77-04-23 Springfield", """
Grateful Dead 4-23-77 Springfield Civic Center Arena, Springfield, Mass.
sbd > r > dat
«Sugaree», «El Paso», «Loser», «Lazy Lightning» > «Supplication», «Peggy-O»
""", "1977-04-23", "Springfield Civic Center Arena", "Springfield", "MA", 6),
        ("box1/77-04-30 Palladium", """
Grateful Dead 4-30-77 The Palladium, New York, N.Y.
sbd > c > c > dat
«Mississippi Half-Step Uptown Toodeloo», «Scarlet Begonias» > «Fire on the Mountain», «Terrapin Station», «Sugar Magnolia»
""", "1977-04-30", "The Palladium", "New York", "NY", 5),
        ("box2/77-05-19 Fox", """
Grateful Dead 5-19-77 Fox Theatre, Atlanta, Ga.
sbd > r > r > dat
«Promised Land», «Sugaree», «El Paso», «Peggy-O», «Looks Like Rain», «Row Jimmy», «Passenger», «Loser»
""", "1977-05-19", "Fox Theatre", "Atlanta", "GA", 8)]:
        d = f"{root}/{sub}"
        s = c.text(f"{d}/list.txt", body)
        c.audio(d, seq("track{t:02}.flac", [n]), span=(200, 900))
        c.show(d, "Grateful Dead", day, v, city, st, s)


@case("text-order-disagrees-and-says-so")
def _(c):
    d = "Bright Eyes 2002-10-19 Knitting Factory NYC"
    c.text(f"{d}/tracklist.txt", """
Bright Eyes, Knitting Factory, NYC, 10/19/2002
(order typed from memory, trust the file names over this)
1 Lover I Don't Have to Love
2 Method Acting
3 Bowl of Oranges
4 You Will. You? Will. You? Will. You? Will.
5 False Advertising
6 Waste of Paint
""", eol="\n")
    s = c.audio(d, """
be_01_«Method Acting».mp3
be_02_«Lover I Don't Have to Love».mp3
be_03_«You Will. You_ Will. You_ Will. You_ Will.|You Will. You? Will. You? Will. You? Will.».mp3
be_04_«Bowl of Oranges».mp3
be_05_«Waste of Paint».mp3
be_06_«False Advertising».mp3
""", codec="mp3", kbps=192)
    c.show(d, "Bright Eyes", "2002-10-19", "Knitting Factory", "New York", "NY", s)


@case("pandemic-livestream")
def _(c):
    d = "Molly Tuttle - livestream from Station Inn (no audience) - 2020-05-15"
    s = c.audio(d, """
01. «Million Miles».opus
02. «Take the Journey».opus
03. «Sleepwalking».opus
04. «She's a Rainbow».opus
05. «Light Came In (Power Went Out)».opus
06. «White Freightliner Blues».opus
""", codec="opus", rate=48000, artist="Molly Tuttle", span=(170, 340))
    c.show(d, "Molly Tuttle", "2020-05-15", "Station Inn", "Nashville", None, s)


@case("abbreviated-dead-setlist")
def _(c):
    d = "gd83-10-15"
    c.text(f"{d}/gd83-10-15.txt", """
GD 10/15/83 Hartford Civic Center, Hartford CT
AUD > C > D

I: Bucket, Sugaree, Big River, Cumberland
II: Scarlet > Fire, Playin > China Doll > Playin
E: Not Fade Away
""")
    c.audio(d, seq("gd83-10-15s1t{t:02}.shn", [4]) + seq("gd83-10-15s2t{t:02}.shn", [5]) + ["gd83-10-15s3t01.shn"],
            codec="shorten", span=(330, 900))
    c.show(d, "Grateful Dead", "1983-10-15", "Hartford Civic Center", "Hartford", "CT",
           ["Hell in a Bucket", "Sugaree", "Big River", "Cumberland Blues", "Scarlet Begonias", "Fire on the Mountain",
            "Playing in the Band", "China Doll", "Playing in the Band", "Not Fade Away"])


@case("spelled-out-date-in-words")
def _(c):
    d = "Songs Ohia - Bloomington - Second Story"
    s = c.text(f"{d}/about this tape.txt", """
Songs: Ohia at Second Story, Bloomington, Indiana
the twenty-first of September, 2002

recorded by a friend on a dictaphone, cleaned up a bit by me

tape side one
   «Farewell Transmission»
   «I've Been Riding with the Ghost»
   «Just Be Simple»
tape side two
   «Hold On Magnolia»
   «John Henry Split My Heart»
""", eol="\n")
    c.audio(d, ["so-1-1.mp3", "so-1-2.mp3", "so-1-3.mp3", "so-2-1.mp3", "so-2-2.mp3"], codec="mp3", ch=1, kbps=96)
    c.show(d, "Songs: Ohia", "2002-09-21", "Second Story", "Bloomington", "IN", s)


@case("track-of-applause-and-dj")
def _(c):
    d = "R.L. Burnside WFMU"
    s = c.text(f"{d}/burnside.txt", """
R.L. BURNSIDE - live on WFMU, East Orange NJ - 24 Oct 1996
1) dj intro
2) «Poor Black Mattie»
3) «Goin' Down South»
4) «Long Haired Doney»
5) «Jumper on the Line»
6) dj outro
""")
    c.audio(d, seq("rl-{t}.mp3", [6]), codec="mp3", kbps=128, secs=clock("0:44 4:12 5:01 3:47 4:30 1:15"))
    c.show(d, "R.L. Burnside", "1996-10-24", "WFMU", "East Orange", "NJ", ["DJ Intro"] + s + ["DJ Outro"])


@case("wsp-two-sources-shn-and-flac")
def _(c):
    root = "Panic"
    a, b = f"{root}/wsp1998-10-31.sbd.shnf", f"{root}/wsp1998-10-31.mk4.flac16"
    body = """
Widespread Panic
UNO Lakefront Arena
New Orleans, LA
10/31/1998

{src}

01 «Let's Get Down to Business» 5:20
02 «Tallboy» 6:11
03 «Radio Child» 5:45
04 «Travelin' Light» 6:02
05 «Rebirtha» 9:40
06 «Red Beans» 6:15
07 «I Walk on Guilded Splinters» 8:55
08 «Greta» 11:30
09 «Superstition» 7:03
"""
    k = clock("5:20 6:11 5:45 6:02 9:40 6:15 8:55 11:30 7:03")
    s = c.text(f"{a}/wsp98-10-31.txt", body.replace("{src}", "SBD > DAT > CDR"))
    c.audio(a, seq("wsp98-10-31t{t:02}.shn", [9]), codec="shorten", secs=k)
    c.text(f"{b}/wsp1998-10-31.mk4.txt", body.replace("{src}", "AUD: Schoeps MK4 > V2 > DA-P1, 60 ft back"))
    c.audio(b, seq("wsp1998-10-31t{t:02}.flac", [9]), secs=[x + 1.4 for x in k])
    for d in (a, b):
        c.show(d, "Widespread Panic", "1998-10-31", "UNO Lakefront Arena", "New Orleans", "LA", s)


@case("old-crow-with-a-review-at-the-top")
def _(c):
    d = "ocms2005-08-26 New Daisy Memphis"
    s = c.text(f"{d}/ocms.txt", """
I drove over from Little Rock for this and it was worth every minute, 104 degrees in the room and nobody left. Ketch broke
two strings in the first three numbers. The recording is a little boomy on the left until I moved the stand after Tell It to Me.

Old Crow Medicine Show
New Daisy Theatre
Memphis, TN
Friday, August 26, 2005

1. «Tear It Down»
2. «Hard to Tell»
3. «Tell It to Me»
4. «Big Time in the Jungle»
5. «Take 'Em Away»
6. «CC Rider»
7. «Hard to Love»
8. «Cocaine Habit»
9. «Wagon Wheel»
""")
    c.audio(d, seq("ocms05-08-26_{t}.flac", [9]), span=(150, 330))
    c.show(d, "Old Crow Medicine Show", "2005-08-26", "New Daisy Theatre", "Memphis", "TN", s)


@case("double-encoded-utf8-names")
def _(c):
    d = "CafÃ© Tacvba - Metropólitan 2005"
    s = c.text(f"{d}/cafeta.txt", """
Café Tacvba
Teatro Metropólitan, México D.F.
8 de octubre de 2005

1. «Eres»
2. «Las flores»
3. «La ingrata»
4. «Chilanga banda»
5. «El baile y el salón»
6. «Ojalá que llueva café»
7. «Cómo te extraño mi amor»
""")
    c.audio(d, """
1 Eres.mp3
2 Las flores.mp3
3 La ingrata.mp3
4 Chilanga banda.mp3
5 El baile y el salÃ³n.mp3
6 Ojalá que llueva cafÃ©.mp3
7 CÃ³mo te extraÃ±o mi amor.mp3
""", codec="mp3", kbps=192)
    c.show(d, "Café Tacvba", "2005-10-08", "Teatro Metropólitan", "Mexico City", "Mexico", s, cityAlso=["México D.F."])


@case("bandname-is-a-number")
def _(c):
    d = "311 - 3-11-2004 New Orleans Arena"
    s = c.text(f"{d}/311day.txt", """
311
3/11/04 (311 Day!)
New Orleans Arena, New Orleans, LA

1. «Freak Out»
2. «Beautiful Disaster»
3. «Down»
4. «Come Original»
5. «All Mixed Up»
6. «Amber»
7. «Creatures (For a While)»
8. «Feels So Good»
""")
    c.audio(d, seq("{t:02}. 311.mp3", [8]), codec="mp3", kbps=192)
    c.show(d, "311", "2004-03-11", "New Orleans Arena", "New Orleans", "LA", s)


@case("date-only-in-the-checksum-file-name")
def _(c):
    d = "keller williams mystic theater petaluma"
    s = c.audio(d, """
01 «Freeker by the Speaker».flac
02 «Breathe».flac
03 «Best Feeling».flac
04 «Kidney in a Cooler».flac
05 «One Hit Wonder».flac
06 «Novelty Song».flac
07 «Gate Crashers Suck».flac
""", span=(240, 640))
    c.sums(d, "kw2001-02-16.ffp")
    c.show(d, "Keller Williams", "2001-02-16", "Mystic Theater", "Petaluma", None, s)


@case("month-and-year-only-ordinary-names")
def _(c):
    d = "Guided by Voices - Khyber Pass, Philadelphia, June 94"
    s = c.audio(d, """
01 «Exit Flagger».mp3
02 «Tractor Rape Chain».mp3
03 «Echos Myron».mp3
04 «I Am a Scientist».mp3
05 «Gold Star for Robot Boy».mp3
06 «Shocker in Gloomtown».mp3
07 «Hot Freaks».mp3
""", codec="mp3", kbps=128, span=(80, 220))
    c.show(d, "Guided by Voices", None, "Khyber Pass", "Philadelphia", None, s, partialDate="1994-06")


@case("alison-krauss-clean-shn")
def _(c):
    d = "akus1995-07-22.shnf"
    s = c.text(f"{d}/akus1995-07-22.txt", """
Alison Krauss & Union Station
Grass Valley Father's Day... wrong, this is the July one:
Winterhawk Festival
Rothvoss Farm, Ancramdale, NY
7/22/95 (Sat.)

SBD > D7 > SHN

1. «Every Time You Say Goodbye»
2. «Steel Rails»
3. «Oh, Atlanta»
4. «Baby, Now That I've Found You»
5. «Cluck Old Hen»
6. «When You Say Nothing at All»
7. «Two Highways»
8. «In the Palm of Your Hand»
""")
    c.audio(d, seq("akus95-07-22-{t:02}.shn", [8]), codec="shorten", span=(150, 320))
    c.sums(d, "akus95-07-22.md5", "md5")
    c.show(d, "Alison Krauss & Union Station", "1995-07-22", "Winterhawk Festival", "Ancramdale", "NY", s,
           venueAlso=["Rothvoss Farm", "Winterhawk Bluegrass Festival"])


@case("retagged-copy-of-the-same-flacs")
def _(c):
    a, b = "Neko Case/nc2006-04-07", "Sorted/Neko Case - 2006-04-07 - Lee's Palace, Toronto, ON"
    s = c.text(f"{a}/nc2006-04-07.txt", """
Neko Case
Lee's Palace
Toronto, Ontario
April 7, 2006

SP-BMC-2 > Edirol R-1 (WAV) > Audacity > FLAC, flac fingerprints attached

01 «Favorite»
02 «A Widow's Toast»
03 «Star Witness»
04 «Hold On, Hold On»
05 «Maybe Sparrow»
06 «Deep Red Bells»
07 «That Teenage Feeling»
08 «John Saw That Number»
09 «Furnace Room Lullaby»
""", eol="\n")
    c.audio(a, seq("nc2006-04-07t{t:02}.flac", [9]), span=(140, 300))
    c.sums(a, "nc2006-04-07.ffp")
    c.copy(a, b, names=[f"{i:02} {x}.flac" for i, x in enumerate(s, 1)], title=s, artist="Neko Case", date="2006-04-07",
           album="2006-04-07 - Lee's Palace, Toronto, ON", track=True, pic=True)
    v = ("Neko Case", "2006-04-07", "Lee's Palace", "Toronto", "ON")
    c.show(a, *v, s)
    c.show(b, *v, s, dup=a, dupEither=True)


@case("filler-by-another-band")
def _(c):
    d = "Hot Tuna 1973-11-19 w filler"
    s = c.text(f"{d}/tuna.txt", """
HOT TUNA
Academy of Music, New York, NY, Nov. 19 1973

1.  «Walkin' Blues»
2.  «Ode for Billy Dean»
3.  «Candy Man»
4.  «Keep Your Lamps Trimmed and Burning»
5.  «Come Back Baby»
6.  «Rock Me Baby»

to fill the disc:

COMMANDER CODY & HIS LOST PLANET AIRMEN
Armadillo World Headquarters, Austin, TX, Nov. 22 1973
7.  «Hot Rod Lincoln»
8.  «Seeds and Stems (Again)»
9.  «Lost in the Ozone»
""")
    c.audio(d, seq("Track {t:02}.shn", [9]), codec="shorten", span=(180, 800))
    p = c.paths(d)
    c.show(d, "Hot Tuna", "1973-11-19", "Academy of Music", "New York", "NY", s[:6], files=p[:6])
    c.show(d, "Commander Cody & His Lost Planet Airmen", "1973-11-22", "Armadillo World Headquarters", "Austin", "TX", s[6:],
           files=p[6:])


@case("coltrane-ordinary-jazz")
def _(c):
    d = "John Coltrane Quartet 1962-11-17 Konserthuset, Stockholm"
    s = c.audio(d, """
01 Introduction.flac
02 «Bye Bye Blackbird».flac
03 «The Inch Worm».flac
04 «Ev'ry Time We Say Goodbye».flac
05 «Mr. P.C.».flac
06 «My Favorite Things».flac
""", ch=1, nohash=True, secs=clock("0:31 19:40 7:11 5:24 14:50 21:03"), artist="John Coltrane Quartet", track=True)
    c.show(d, "John Coltrane Quartet", "1962-11-17", "Konserthuset", "Stockholm", None, ["Introduction"] + s,
           bandAlso=["John Coltrane"])


@case("unknown-german-band-from-a-flyer")
def _(c):
    d = "Nordlicht Kapelle"
    s = c.text(f"{d}/konzert.txt", """
Nordlicht Kapelle
Jugendzentrum Alte Molkerei, Oldenburg
Freitag, 13. Mai 2005, Eintritt 4 Euro

01 «Nebelhorn»
02 «Kein Bus nach Hause»
03 «Siebzehn Grad»
04 «Der letzte Kutter»
05 «Nebelhorn (Zugabe)»
""", enc="latin-1")
    c.audio(d, seq("{t:02}.ogg", [5]), codec="vorbis")
    c.show(d, "Nordlicht Kapelle", "2005-05-13", "Jugendzentrum Alte Molkerei", "Oldenburg", None, s)


@case("metallica-day-first-folder-iso-text")
def _(c):
    d = "Metallica 03.09.1991 (Copenhagen Gentofte)"
    s = c.text(f"{d}/met.txt", """
METALLICA
Gentofte Stadion, Copenhagen, Denmark
1991-09-03  (Monsters of Rock warm-up)
AUD > TDK MA90 > CDR

A: «Enter Sandman», «Creeping Death», «Harvester of Sorrow», «Fade to Black», «Sad but True»,
«Master of Puppets»
B: «Seek & Destroy», «For Whom the Bell Tolls», «One», «Whiplash», «Last Caress», «Am I Evil?», «Battery»
""")
    c.audio(d, seq("met91_{n:02}.mp3", [6, 7]), codec="mp3", kbps=192)
    c.show(d, "Metallica", "1991-09-03", "Gentofte Stadion", "Copenhagen", "Denmark", s)


@case("part-of-the-show-in-another-folder-same-audio")
def _(c):
    a, b = "Phish/1992-04-21 Redwood Acres, Eureka CA", "Phish/oddities"
    t = ["Runaway Jim", "Foam", "Sparkle", "Stash", "Rift", "Fly Famous Mockingbird", "All Things Reconsidered", "Cavern",
         "The Curtain", "Tube", "Mound", "Harry Hood", "Fee", "Terrapin", "Good Times Bad Times"]
    c.audio(a, [f"{i:02} {x}.flac" for i, x in enumerate(t, 1)], title=t, artist="Phish", track=True,
            album="1992-04-21 Redwood Acres Fairgrounds, Eureka, CA")
    c.copy(a, b, only=slice(11, 14))
    v = ("Phish", "1992-04-21", "Redwood Acres Fairgrounds", "Eureka", "CA")
    c.show(a, *v, t)
    c.show(b, *v, t[11:14], dup=a)
