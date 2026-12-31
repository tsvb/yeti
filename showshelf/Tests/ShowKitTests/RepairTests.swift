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
