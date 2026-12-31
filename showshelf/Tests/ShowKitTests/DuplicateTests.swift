import Testing
@testable import ShowKit

/// A folder of songs with the given lengths; `sound` names the audio, so the same name means the same bytes.
private func folder(_ path: String, _ seconds: [Double], _ codec: AudioCodec = .flac, sound: String? = nil) -> [InputFile] {
    let titles = ["Wilson", "Reba", "Lawn Boy", "Bathtub Gin", "Possum"]
    return seconds.enumerated().map { i, s in
        var a = AudioInfo()
        a.codec = codec; a.sampleRate = 44100; a.frames = Int64(s * 44100); a.audioHash = "\(sound ?? path)-\(i)"
        return InputFile(path: "\(path)/0\(i + 1) \(titles[i]).\(codec == .mp3 ? "mp3" : "flac")", size: Int64(s * 90000), audio: a)
    }
}
private func shows(_ files: [InputFile]) -> [SortedShow] { Sorter.sort(files).shows }
private let night = "Phish 1997-11-17 McNichols Arena, Denver, CO", lengths = [301.27, 655.9, 412.44, 743.61, 520.08]

@Test func aConvertedCopyIsPutAway() {
    let got = shows(folder(night, lengths) + folder("car/" + night, lengths.map { $0 + 0.05 }, .mp3))
    #expect(got.count == 1 && got[0].duplicates.map(\.match) == [.sameRecordingOtherFormat])
}

@Test(arguments: [
    lengths.map { $0 + 1.38 },
    [301.9, 654.6, 412.9, 744.7, 519.2],
    [301.27, 655.9, 412.44, 743.61, 521.2],
]) func anotherTapeOfTheNightStays(_ other: [Double]) {
    let got = shows(folder(night, lengths) + folder("aud/" + night, other, .mp3))
    #expect(got.count == 2 && got.allSatisfy { $0.duplicates.isEmpty && $0.otherSources.count == 1 })
}

@Test func aConversionWithGuessedLengthsIsPutAway() {
    let off = [0.47, -0.2, -0.49, 0.41, 0.22]
    #expect(shows(folder(night, lengths) + folder("car/" + night, zip(lengths, off).map(+), .mp3)).count == 1)
    // Two lossless files have no guessed lengths.
    #expect(shows(folder(night, lengths) + folder("aud/" + night, zip(lengths, off).map(+))).count == 2)
    // Off by the same amount all the way: another deck, started a moment later.
    #expect(shows(folder(night, lengths) + folder("aud/" + night, lengths.map { $0 + 0.8 }, .mp3)).count == 2)
}

@Test func earlyAndLateAreTwoShows() {
    let place = "Bill Evans 1974-01-12 Village Vanguard, New York, NY"
    #expect(shows(folder(place + " early show", lengths) + folder(place + " late show", lengths, .mp3)).count == 2)
}

@Test func tapesCutToOneLengthProveNothing() {
    let cut = [300.0, 300, 300, 300, 187.3]
    #expect(shows(folder(night, cut) + folder("aud/" + night, cut, .mp3)).count == 2)
}

@Test func brokenDownloadsAreNoCopies() {
    let empty = [0.0, 0, 0]
    #expect(shows(folder(night, empty, sound: "none") + folder("Phish 1998-11-02 E Center, West Valley City, UT", empty, sound: "none")).count == 2)
}

@Test func oneRecordingUnderTwoDaysIsAsked() {
    let got = shows(folder(night, lengths, sound: "a") + folder("Phish 1997-11-19 Assembly Hall, Champaign, IL", lengths, sound: "a"))
    #expect(got.count == 1 && got[0].date.certainty == .unsure && got[0].questions.contains { $0.topic == .date && $0.choices.count == 2 })
}
