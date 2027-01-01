import Testing
@testable import ShowKit

@Suite struct DateDoubtTests {
    @Test(arguments: ["The label says May 8 2005 but that is wrong, the ticket has the 7th", "los primos anoche en la plaza, te mando cuatro", "maar het optreden was drie weken eerder, op 6 maart", "enregistrement quelques jours avant, bobine non datée", "ontem no porto foi demais, melhor show", "4 FEB 1978 とあるがミスプリント"])
    func anotherDay(_ s: String) { #expect(DateDoubts.speaksOfAnotherDay(s)) }

    @Test(arguments: ["3. The Night Before the Morning After", "Yesterday", "folder date is wrong, ticket stub says 25/4/88", "the venue name is wrong for 2012-03-09", "recorded May 8 1977 from the balcony"])
    func theSameDay(_ s: String) { #expect(!DateDoubts.speaksOfAnotherDay(s)) }

    @Test func twoDays() {
        #expect(DateDoubts.leavesTwoDays("Tin Owls 11 or 12 june 2001") && DateDoubts.leavesTwoDays("Tin Owls 12 ou 13 mai 1999"))
        #expect(!DateDoubts.leavesTwoDays("Tin Owls Do or Die 5 sept 2001") && !DateDoubts.leavesTwoDays("2 of 3 Tin Owls 5 sept 2001"))
    }

    @Test func aYearWithAQuestionMark() { #expect(DateDoubts.doubtsYear("tin owls, leeds\n9 nov (2019? or the year before)", 2019) && !DateDoubts.doubtsYear("tin owls 2019\nReady? Go", 2019)) }

    @Test func sentAndDownloaded() {
        #expect(DateDoubts.isSent("AUD-20190622-WA0003") && DateDoubts.isSent("WhatsApp Audio 2018-03-05 at 9.14.40 PM") && !DateDoubts.isSent("walk 20190622"))
        #expect(DateDoubts.isDownload("Tin Owls - Long Road [qZ3x_TmPa8c]") && !DateDoubts.isDownload("Long Road [live version]") && !DateDoubts.isDownload("Long Road [remastered1]"))
    }

    @Test func aTownCalledMar() {
        #expect(DateScanner.scan("Viña del Mar, 12 de agosto de 1994").first { $0.isComplete }?.dates == [ShowDate(1994, 8, 12)])
        #expect(DateScanner.scan("Mar, 12 1994").first?.dates == [ShowDate(1994, 3, 12)])
    }

    @Test(arguments: ["Published on May 9, 2014", "Stand letzte Änderung 03.02.2006", "Week of air:  August 6, 1983", "uitgezonden woensdag 4 juni 1980", "sent nov 3 2015", "nadane 11.11.2001"])
    func notTheNight(_ l: String) {
        let t = "Tin Owls\nMill Hall, Leeds\n\(l)\n\n1. Long Road\n2. Weather\n"
        #expect(ShowTextParser.parse(t, path: "a/info.txt").date?.isComplete != true)
    }
}
