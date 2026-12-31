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
