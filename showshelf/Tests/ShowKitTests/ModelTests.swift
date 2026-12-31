import Testing
@testable import ShowKit

@Test func dateTextShowsUnknownParts() {
    #expect(ShowDate(1977, 5, 8).text == "1977-05-08")
    #expect(ShowDate(1984).text == "1984-??-??")
}

@Test func unknownValueIsNeverSure() {
    #expect(Finding<String>(nil, .sure).certainty == .unsure)
}
