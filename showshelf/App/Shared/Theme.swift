import SwiftUI

/// The look is one idea: a shelf of labeled tapes. Dates are the labels, set large in fixed-width type so
/// they line up; everything else is the system's own type, color and controls. The one accent is in the asset catalog.
extension Font {
    static let spine = Font.system(.title2, design: .monospaced, weight: .medium)
    static let spineLarge = Font.system(.largeTitle, design: .monospaced, weight: .medium)
    static let spineSmall = Font.system(.body, design: .monospaced)
    static let trackNumber = Font.system(.callout, design: .monospaced)
}

extension View {
    /// The main button of a screen. The label color is ours because the accent is light in dark mode.
    func mainAction() -> some View {
        buttonStyle(.borderedProminent).foregroundStyle(Color("OnAccent"))
    }

    /// A flat card, like the paper insert of a tape case.
    func card() -> some View {
        background(.background.secondary, in: .rect(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(.separator) }
    }
}
