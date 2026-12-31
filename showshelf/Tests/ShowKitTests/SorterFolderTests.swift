import Testing
@testable import ShowKit

/// Small folders, each with one trap.
private func sorted(_ names: [String], texts: [String: String] = [:], seconds: Double = 240, tags: (String) -> RawTags = { _ in RawTags() }) -> [String] {
    var files = names.map { n -> InputFile in var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(seconds) * 44100; a.tags = tags(n); return InputFile(path: n, size: 1000 + Int64(n.utf8.count), audio: a) }
    files += texts.map { InputFile(path: $0.key, size: 100, text: Array($0.value.utf8)) }
    return Sorter.sort(files).shows.map { "\($0.band.value ?? "?") \($0.date.value?.text ?? "?") \($0.tracks.count)" }.sorted()
}

@Test func pathsFlattenedIntoNamesAreFoldersAgain() {
    let songs = ["01 Bertha", "02 Sugaree", "03 Deal"]
    let got = sorted(songs.map { "dump/Tapes~Jerry Garcia Band~1983-06-01 Roseland Ballroom New York NY~\($0).mp3" } + songs.map { "dump/Tapes~Little Feat~1977-08-04 Rainbow Theatre London~\($0).mp3" })
    #expect(got == ["Jerry Garcia Band 1983-06-01 3", "Little Feat 1977-08-04 3"])
}

@Test func aListOfTapesDealsOutTheSides() {
    let list = "Tape 1: Little Feat, Ebbets Field, Denver 7/19/73\n  a: Willin', Two Trains\n  b: Dixie Chicken, Tripe Face Boogie\n\nTape 2: Hot Tuna - Fillmore West, San Francisco, July 3 1971\n  a: Candy Man, True Religion\n  b: Uncle Sam Blues\n"
    let got = sorted(["Box/tape01a.mp3", "Box/tape01b.mp3", "Box/tape02a.mp3", "Box/tape02b.mp3"], texts: ["Box/list.txt": list], seconds: 2700)
    #expect(got.map { $0.split(separator: " ").dropLast().joined(separator: " ") } == ["Hot Tuna 1971-07-03", "Little Feat 1973-07-19"])
}

@Test func aPhonesNightRunsPastMidnight() {
    let got = sorted(["Voice Recorder/20190803_225502 lucinda williams the ark.m4a", "Voice Recorder/20190803_231140.m4a", "Voice Recorder/20190804_000312.m4a", "Voice Recorder/20190914_203000 los lobos.m4a", "Voice Recorder/20190914_204100.m4a"])
    #expect(got == ["Los Lobos 2019-09-14 2", "Lucinda Williams 2019-08-03 3"])
}

@Test func anUnderscoreStandsForASlash() {
    #expect(NameParser.parse("10_19_02 The Ark").date?.dates.first?.text == "2002-10-19")
    #expect(NameParser.parse("10:19:02 The Ark").date?.dates.first?.text == "2002-10-19")
    #expect(NameParser.parse("01_02 Song").date == nil)
}

@Test func aSmudgedLabelIsADoubt() {
    let files = ["01.mp3", "02.mp3", "03.mp3"].map { n -> InputFile in var a = AudioInfo(); a.sampleRate = 44100; a.frames = 300 * 44100; return InputFile(path: "Box/x/" + n, size: 9, audio: a) }
    let text = InputFile(path: "Box/x/info.txt", size: 9, text: Array("Little Feat\nEbbets Field, Denver\nNov 17 1975 (label is smudged, 75 or 76)\n\n1. Willin'\n2. Two Trains\n3. Dixie Chicken\n".utf8))
    let show = Sorter.sort(files + [text]).shows[0]
    #expect(show.date.certainty == .unsure && show.questions.contains { $0.topic == .date })
}

@Test func theNoteSaysTheFolderIsWrong() {
    let got = sorted(["Pile/unknown jimmy herring band/a1.flac", "Pile/unknown jimmy herring band/a2.flac"], texts: ["Pile/unknown jimmy herring band/who.txt": "The folder is wrong, this isn't one of his own bands, it's the Aquarium Rescue Unit. Georgia Theatre in Athens, Georgia, sometime in 1992."])
    #expect(got.first?.hasPrefix("Aquarium Rescue Unit") == true)
}

@Test func numbersOnASpindleAreNoDiscs() {
    let got = sorted((1...3).flatMap { t in ["cd 07", "cd 08 (Little Feat, Ebbets Field)", "cd 15"].map { "rips/\($0)/Track 0\(t).flac" } })
    #expect(got.count == 3)
    #expect(sorted((1...3).flatMap { t in ["cd 1", "cd 2"].map { "Little Feat 1977-08-04/\($0)/Track 0\(t).flac" } }) == ["Little Feat 1977-08-04 6"])
}

@Test func aFolderCalledDeadIsTheGratefulDeadBefore1996() {
    let songs = ["01 Bertha.flac", "02 Loser.flac", "03 El Paso.flac"]
    #expect(sorted(songs.map { "dead/5-8-77 Barton Hall/" + $0 }) == ["Grateful Dead 1977-05-08 3"])
    #expect(sorted(songs.map { "The Dead 2003-06-15 Bonnaroo/" + $0 }) == ["The Dead 2003-06-15 3"])
}

@Test func theNotesSayWhichNight() {
    let songs = ["01 Wilson.m4a", "02 Reba.m4a", "03 Lawn Boy.m4a"]
    #expect(sorted(songs.map { "Phish/Hampton 98 n2/" + $0 }, texts: ["Phish/Hampton 98 n2/dates.txt": "hampton coliseum, hampton va\nn1 = 11/20/98, n2 = 11/21/98\n"]) == ["Phish 1998-11-21 3"])
}

@Test func oneBandOfABillIsNamed() {
    let got = sorted(["1. Two Sevens Clash.flac", "2. Natty Never Get Weary.flac", "3. International Herb.flac"].map { "reggae/Culture + Mighty Diamonds Sunsplash 87 (Culture only)/" + $0 }, texts: ["reggae/Culture + Mighty Diamonds Sunsplash 87 (Culture only)/tape.txt": "Reggae Sunsplash X, Montego Bay, Aug 21 1987\n"])
    #expect(got == ["Culture 1987-08-21 3"])
}

private let three = ["01 One.flac", "02 Two.flac", "03 Three.flac"]

@Test(arguments: [
    ("etree/builttospill1999-04-09", "Built to Spill 1999-04-09 3"),
    ("etree/philandfriends2001-04-13.shnf", "Phil Lesh & Friends 2001-04-13 3"),
    ("live/2019-08-03 king gizz hordern", "King Gizzard & the Lizard Wizard 2019-08-03 3"),
    ("Jazz/1980 05 18 keystone korner getz", "Stan Getz 1980-05-18 3"),
    ("pickin/Seldom Scene @ Birchmere 1-1-87 (new yrs eve, they went past midnite)", "The Seldom Scene 1986-12-31 3"),
]) func shortNamesInFolders(_ folder: String, _ want: String) {
    #expect(sorted(three.map { folder + "/" + $0 }) == [want])
}

@Test(arguments: [
    ("not gwar. folder says gwar but its BURN THE PRIEST, before they were lamb of god. alley katz, richmond va, nov 20 1998. relabel this some day", "Burn the Priest 1998-11-20 3"),
    ("mis-tagged. this folder = slowdive, lounge ax, chicago il, nov 3 1993. somebody burned it over the tags", "Slowdive 1993-11-03 3"),
    ("lol itunes thinks this is GWAR\n\nits actually BIKINI KILL @ ABC NO RIO, new york ny, april 10 1993\n\n1 rebel girl\n2 carnival\n3 double dare ya\n", "Bikini Kill 1993-04-10 3"),
]) func aCorrectionBeatsTheFolder(_ note: String, _ want: String) {
    #expect(sorted(three.map { "shows/GWAR hampton coliseum/" + $0 }, texts: ["shows/GWAR hampton coliseum/note.txt": note]) == [want])
}

@Test(arguments: [
    ("山下洋輔トリオ\n新宿ピットイン(東京)\n昭和49年(1974年)7月7日\n", "1974-07-07"),
    ("Jazz Jamboree '65, Filharmonia Narodowa, Warszawa, 30 X 1965\nKrzysztof Komeda Quintet\n", "1965-10-30"),
    ("Free show downtown, Aug. 9, 2002. Joyful Noise -> Sahib Teri Bandi -> Crow Jane\n", "2002-08-09"),
    ("From: \"D\"\nSubject: neko\nDate: Sun, 23 Apr 2006 23:40:07 -0700\n\nIt's up. Last night, the Great American Music Hall.\n", "2006-04-22"),
    ("Marilyn Horne, mezzo-soprano\nCivic Opera House, Chicago, Illinois, Jan. 28th, 1979, WFMT broadcast\n", "1979-01-28"),
]) func datesInOddPlaces(_ note: String, _ want: String) {
    let got = sorted(three.map { "tapes/box 9/" + $0 }, texts: ["tapes/box 9/note.txt": note])
    #expect(got.count == 1 && got[0].contains(want))
}

@Test func aBroadcastDateIsNotTheShows() {
    #expect(!sorted(three.map { "TV/Harbor Lights/" + $0 }, texts: ["TV/Harbor Lights/p.txt": "HARBOR LIGHTS\nChannel: BBC4\nShown: 14 November 2009 (repeat, no idea when it was filmed)\n"]).joined().contains("2009"))
}

private func asked(_ folder: String) -> (room: String?, certainty: Certainty?, questions: Int) {
    let files = three.map { n -> InputFile in var a = AudioInfo(); a.sampleRate = 44100; a.frames = 44100 * 240; return InputFile(path: folder + "/" + n, size: 1000 + Int64(n.utf8.count), audio: a) }
    let show = Sorter.sort(files).shows.first
    return (show?.place.value?.venue, show?.place.certainty, show?.questions.filter { q in q.topic == .venue }.count ?? 0)
}

@Test func whatIsLeftOfAFolderNameIsOfferedAsTheRoom() {
    let a = asked("gigs/big thief - marlow arms - 24 may 2017")
    #expect(a.room?.lowercased() == "marlow arms" && a.certainty == .unsure && a.questions == 1)
    #expect(asked("gigs/big thief - summer tour - 24 may 2017").room == nil)
}

@Test func twoNightsInOneLineAreNotADate() {
    #expect(!sorted(three.map { "tapes/box 9/" + $0 }, texts: ["tapes/box 9/note.txt": "Caetano Veloso & Gilberto Gil\nTeatro Castro Alves, Salvador, Bahia\n20 e 21 de julho de 1969\n"]).joined().contains("1969-07-21 "))
}
