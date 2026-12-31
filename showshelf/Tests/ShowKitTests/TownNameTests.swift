import Testing
@testable import ShowKit

private let rows = townLanguageRows.split(whereSeparator: { $0 == "|" || $0 == "\n" }).map { $0.split(separator: ",").map(String.init) }

@Test func oneTownInTwoLanguagesIsOneTown() {
    for (a, b) in [("Milano", "Milan"), ("München", "Munich"), ("Praha", "Prague"), ("København", "Copenhagen"), ("Gent", "Ghent"), ("Köln", "Cologne"), ("Warszawa", "Varsovia"), ("東京", "Tokyo"), ("Москва", "Moscow"), ("Nueva York", "NYC")] {
        #expect(Names.sameCity(a, b), "\(a) = \(b)")
    }
    for r in rows { for n in r { #expect(Names.sameCity(n, r[0]), "\(n) = \(r[0])") } }
}

@Test func differentTownsNeverMatch() {
    // No spelling stands for two towns, and no two towns of the list match.
    for (i, r) in rows.enumerated() {
        for s in rows[(i + 1)...] { for a in r { for b in s where Names.sameCity(a, b) { Issue.record("\(a) is \(r[0]) and \(b) is \(s[0])") } } }
    }
    for (a, b) in [("Milan", "Munich"), ("Freiburg", "Fribourg"), ("Leuven", "Louvain-la-Neuve"), ("Lyon", "Lyons"), ("Den Haag", "Den Bosch"), ("Frankfurt", "Frankfurt Oder"), ("Vienna", "Vienne"), ("Genoa", "Geneva"), ("Rio", "Rio de Janeiro"),
                   ("Santiago", "San Diego"), ("Saint Petersburg", "Leningrad"), ("Newcastle", "New York"), ("Porto", "Porto Alegre"), ("Brest", "Breslau"), ("Basel", "Baselland"), ("Kobe", "København"), ("Bern", "Berlin")] {
        #expect(!Names.sameCity(a, b), "\(a) is not \(b)")
    }
}
