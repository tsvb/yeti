import Testing
@testable import ShowKit

@Suite struct ShakyBandTests {
    @Test(arguments: [
        ("Soft", "soft ladder 14 feb", "soft ladder, mill hall leeds"), ("Ekersund", "Ekersund 771029", "EKERSUNDS STORBAND"), ("Lindkvist", "Lindkvist 820313", "BENGT LINDKVIST KVARTETT"),
        ("Tin Boy!! Basement", "tin boy basement", "tin boy!! basement"), ("Forró do Moinho ao vivo", "Forró do Moinho ao vivo", ""), ("Ann Lee's Under Mill Wood", "Ann Lee's Under Mill Wood at Joe's", ""),
        ("Notes", "FOLDER05", "Notes - backup"), ("Copper", "Copper 11 March", "COPPER, LEEDS"), ("Copper", "Copper 11 March", "COPPER INN, LEEDS"),
    ])
    func asked(_ band: String, _ folder: String, _ note: String) { #expect(Draft.doubt(band, folder: folder, heads: note.isEmpty ? [] : [[note]]) != nil) }

    @Test(arguments: [
        ("Bill Evans", "Bill Evans 1975", "Bill Evans Trio"), ("Tin Owls", "Tin Owls Live", "Tin Owls live at Mill Hall"), ("Tin Owls", "Tin Owls 1985-06-15", "Tin Owls, Leeds"), ("The Tin Owls", "Tin Owls Friday", "tin owls"),
        ("Kites", "Kites + Ferry Lane 1999-07-19", "Kites + Ferry Lane"), ("Primus", "Primus 1991", "Primus"), ("Miles Davis", "Miles Davis", "Miles Davis Septet"),
    ])
    func notAsked(_ band: String, _ folder: String, _ note: String) { #expect(Draft.doubt(band, folder: folder, heads: [[note]]) == nil) }

    @Test func twoActsOnOnePage() {
        func file(_ n: Int) -> InputFile { var a = AudioInfo(); a.sampleRate = 44100; a.frames = Int64(210 + n * 17) * 44100; return InputFile(path: "TAPE 7/T7-0\(n).wav", size: Int64(n), audio: a) }
        let note = "TAPE 7   (mono)\n\nTHE SLEEPERS\nMill Town Hall, Hobart, 23/5/80\n01 After Rain\n02 Shadow Boat\n03 Ladder\n\nTIN ROOF\nBridge Hotel, Sydney, 19/2/81\n04 Harbor\n05 Long Road\n06 Weather\n"
        let r = Sorter.sort((1...6).map(file) + [InputFile(path: "TAPE 7/TAPE 7.txt", size: 9, text: Array(note.utf8))])
        #expect(r.shows.map(\.band.value) == ["The Sleepers", "Tin Roof"])
        let later = Sorter.sort((1...6).map(file) + [InputFile(path: "TAPE 7/TAPE 7.txt", size: 9, text: Array(note.replacing("TIN ROOF", with: "then\nTIN ROOF").utf8))])
        #expect(later.shows.allSatisfy { $0.band.certainty < .likely || $0.band.value == "The Sleepers" && $0.date.value?.day == 23 })
    }
}
