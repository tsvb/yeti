import Foundation
import ShowKit
import Testing
@testable import ShowShelf

struct LibrarySearchTests {
    let shows = [
        ShelfShow.sample(.sample(id: "barton", band: "The Lamplighters", songs: ["Morning Dew Point", "Saint Stéphane"])),
        ShelfShow.sample(.sample(id: "nye", band: "Medeski, Marlowe & Woods", date: ShowDate(1999, 12, 31),
                                 place: Place(venue: "Slim’s", city: "Zürich", country: "Switzerland"), songs: ["May Queen", "AC/DC Bag"])),
        ShelfShow.sample(.sample(id: "partial", band: "Åke Sørensen Trio", date: ShowDate(1984), place: nil, songs: ["夜の歌", "77 Sunset"])),
    ]

    func find(_ text: String) -> [String] { ShowSearch().updated(for: shows).matches(text, in: shows).map(\.id) }

    @Test(arguments: ["5/8/77", "5-8-77", "05/08/1977", "1977-05-08", "1977/5/8", "5.8.77", "77-05-08", "May 77", "may 1977", "May 8, 1977", "8 May 1977",
                      "May 8th", "5/77", "5/8", "1977-05", "'77", "’77", "1977", "19770508", "770508", "050877", "sat morning 1977".replacingOccurrences(of: "sat ", with: "")])
    func dateStyles(_ text: String) { #expect(find(text) == ["barton"], "\(text)") }

    @Test func otherDates() {
        #expect(find("70s") == ["barton"])
        #expect(find("1980s") == ["partial"])
        #expect(find("1984") == ["partial"])
        #expect(find("31/12/99") == ["nye"])
        #expect(find("dec 31") == ["nye"])
        #expect(find("12/31") == ["nye"])
        #expect(find("5/9/77").isEmpty)
        // "77" may be a year or part of a title.
        #expect(Set(find("77")) == ["barton", "partial"])
        #expect(Set(find("may")) == ["barton", "nye"])
        #expect(find("may queen") == ["nye"])
    }

    @Test func wordsIgnoreAccentsCaseAndPunctuation() {
        #expect(find("zurich") == ["nye"])
        #expect(find("ZÜRICH") == ["nye"])
        #expect(find("slims") == ["nye"])
        #expect(find("slim's") == ["nye"])
        #expect(find("saint steph") == ["barton"])
        #expect(find("ake sorensen") == ["partial"])
        #expect(find("marlowe and woods") == ["nye"])
        #expect(find("marlowe woods 1999") == ["nye"])
        #expect(find("ac/dc") == ["nye"])
        #expect(find("の歌") == ["partial"])
        #expect(find("lamp barton dew") == ["barton"])
        #expect(find("ewe").isEmpty)
        #expect(find("").isEmpty && find("  ,").isEmpty)
        #expect(find("/ - . '").isEmpty)
    }

    @Test func fiveThousandShowsBetweenKeystrokes() {
        let many = (0..<5000).map { n in
            ShelfShow.sample(.sample(id: "\(n)", band: "Band \(n % 40)", date: ShowDate(1960 + n % 60, 1 + n % 12, 1 + n % 28), songs: (0..<20).map { "Song number \(n % 97) part \($0)" }))
        }
        let search = ShowSearch().updated(for: many)
        let clock = ContinuousClock()
        var count = 0
        let time = clock.measure { count = search.matches("band 7 song part 1977", in: many).count }
        #expect(count > 0)
        // Generous: shared CI machines are slow, and this is a debug build.
        #expect(time < .milliseconds(500), "\(time)")
        print("Search over 5,000 shows: \(time)")
    }
}
