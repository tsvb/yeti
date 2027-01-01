import Testing
@testable import ShowKit

@Test(arguments: [
    ("Fish And Whistle=20\nSouvenirs=20\nG=F6teborg=20\n", "Fish And Whistle \nSouvenirs \nGöteborg \n"),
    ("Return-Path: <a@example.com>\nSubject: discs\nDate: Tue, 04 Mar 2003 21:13:55 -0600\n\n> Lone Harbor, The Ark, 11/14/92", "\nLone Harbor, The Ark, 11/14/92"),
    ("ARTIST=Lone Harbor; WHERE=Shreveport LA; WHEN=30 Nov 1985; TITLES=Blue Dog, Paper Town", "Artist: Lone Harbor\nLocation: Shreveport LA\nDate: 30 Nov 1985\n\n1. Blue Dog\n2. Paper Town"),
    (#"{"artist":"Lone Harbor","date":"2017-10-13","set1":["Blue Dog"],"encore":["Paper Town"]}"#, "Artist: Lone Harbor\nDate: 2017-10-13\n\nSet 1:\nBlue Dog\nEncore:\nPaper Town"),
    ("'''Date''': {{date|2023|11|24}}, [[Asbury Park|Asbury Park, NJ]]", "Date: 2023-11-24, Asbury Park, NJ"),
    ("Gratefu1 Harbor l0/2/77\nPort1and\nRow J1mmy\nEyes 0f The Wor1d", "Grateful Harbor 10/2/77\nPortland\nRow Jimmy\nEyes Of The World"),
    ("Bia³a flaga\nTak d³ugo", "Biała flaga\nTak długo"),
    ("Czarne sÅ‚oÅ„ca", "Czarne słońca"),
    // Left alone: gear, codes, a single odd name, ordinary accents
    ("KM140 > V2 > M1 > SBM-1 > D8\nd1t01 Blue Dog\n4U2 Tonight", "KM140 > V2 > M1 > SBM-1 > D8\nd1t01 Blue Dog\n4U2 Tonight"),
    ("Señor Coñac, Île de Ré, Ærø", "Señor Coñac, Île de Ré, Ærø"),
    ("2 + 2 = 5\nE=MC2", "2 + 2 = 5\nE=MC2"),
])
func pageIsMended(_ raw: String, _ want: String) { #expect(Repair.page(raw) == want) }

@Test(arguments: ["", "=", "{", "{\"", "{\"a\":[", "[[", "{{", "]]", "0", "l0/", "=2", "=20", "a=\nb=\n", "&lt;/", "**"])
func brokenPagesDontTrap(_ s: String) { for t in [s, s + s, s + "\n" + s + "\n" + s] { _ = Repair.page(t) } }

/// Pages from computers of other countries, whose letters were kept under other numbers.
struct OldLetterTests {
    @Test(arguments: [
        ("Žluťák\nPříliš tichý kůň\nDěvče z lázní\nČerný vlak\n", "cp1250"), ("Kůň a hvězda, 3. března 1988\nPřítel můj\n", "cp1250"), ("Ćuk na grani\nšarena kiša, što će biti\n", "cp1250"),
        ("giriş\nYağmur altında\nKış güneşi\n", "cp1254"), ("Łódź nocą\nDeszczowa pieśń\nMała wieża\nŻółty liść\n", "cp852"),
        ("Père Lachaise, à côté\nMême les garçons\n", "cp1252"), ("Più in là\nPerché no, città\n", "cp1252"), ("Því miður\nÞað er gott\nSkýin í norðri\n", "cp1252"), ("På fjellet\nSøvnløs natt ved fjæra\n", "cp1252"), ("El niño perdió aquí\nMañana será otro día\n", "cp1252"), ("Forsvunnið ljóð\nØðr\n", "cp1252"),
    ])
    func aPageIsReadWithItsOwnSet(_ text: String, _ set: String) throws {
        #expect(TextFileDecoding.plain(try bytes(text, set)) == text)
    }

    @Test func aTagReadWithTheWrongSetIsPutRight() {
        #expect(tidy("Pøítel mùj") == "Přítel můj" && tidy("Ti si moj šeæer") == "Ti si moj šećer")
        #expect(tidy("Søvnløs natt") == "Søvnløs natt" && tidy("Così è più in là") == "Così è più in là")
        #expect(tidy("Père à côté") == "Père à côté" && tidy("Aquí què") == "Aquí què")
    }

    private func bytes(_ text: String, _ set: String) throws -> [UInt8] {
        let high: [UInt16] = set == "cp852" ? cp852High : set == "cp1250" ? CharsetData.central.unicodeScalars.map { UInt16($0.value) } : cp1252High
        return try text.unicodeScalars.map { u in
            if u.value < 0x80 { return UInt8(u.value) }
            if set == "cp1254", let c: UInt8 = ["Ğ": 0xD0, "İ": 0xDD, "Ş": 0xDE, "ğ": 0xF0, "ı": 0xFD, "ş": 0xFE][u] { return c }
            return UInt8(try #require(high.firstIndex(of: UInt16(u.value))) + 128)
        }
    }
}
