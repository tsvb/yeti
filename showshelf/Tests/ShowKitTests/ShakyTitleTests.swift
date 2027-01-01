import Testing
@testable import ShowKit

@Suite struct ShakyTitleTests {
    @Test(arguments: ["Oktava 012 > UA5 > H120", "mics in the hat, Edirol R-09"])
    func gear(_ s: String) { #expect(Draft.isGearLine(s)) }
    @Test(arguments: ["Long Road > Harbor > Weather", "Zoom", "Broadcast", "Radio Radio, Live", "Matrix, a Love Song for the Zoom Age of Things"])
    func noGear(_ s: String) { #expect(!Draft.isGearLine(s)) }

    @Test(arguments: ["kazetta B oldal", "lado A", "An78a1", "IMG audio 0708", "whole thing (battery low)", "23rd", "Full Set"])
    func aFile(_ s: String) { #expect(Draft.isFileName(s)) }
    @Test(arguments: ["Long Road", "1999", "Side by Side", "On the B Side of Town", "Track of a Tear", "3x5", "25 or 6 to 4", "99 Ladders", "Seven Nights", "Cara Mia"])
    func aSong(_ s: String) { #expect(!Draft.isFileName(s)) }

    private func sorted(_ titles: [String]) -> SortResult {
        let fs = titles.enumerated().map { i, t -> InputFile in var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(210 + i * 17) * 44100; return InputFile(path: "Tin Owls 1985-06-15/0\(i + 1) \(t).flac", size: Int64(i), audio: a) }
        return Sorter.sort(fs)
    }
    @Test(arguments: [["Long Road, wow", "Harbor", "Weather, wow", "Ladder"], ["Long Road", "Harbor > Weather, Ladder, Kite, Sleeper", "Lantern"]])
    func moreThanASong(_ t: [String]) { #expect(sorted(t).shows.allSatisfy { $0.questions.contains { $0.topic == .songs } }) }
    @Test func onlySongs() { #expect(sorted(["Blue Moon", "Harvest Moon", "New Moon", "Shine On Moon"]).shows.allSatisfy { !$0.questions.contains { $0.text.contains("ends in") } }) }

    @Test func anAside() { #expect(Draft.isAside("last one, ask Joe") && Draft.isAside("slow one, no idea") && !Draft.isAside("Ladder, Ladder, Harbor") && !Draft.isAside("Oh Mother, Ask")) }

    @Test func aSongThatIsNotListed() {
        #expect(Draft.saysUnlisted("Pit\nWeather\n\ntrack 4 isn't on the list, never found out") && !Draft.saysUnlisted("On the List\nPit"))
    }
}
