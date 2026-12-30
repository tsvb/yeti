import SwiftUI

/// Seeks to where the jam starts. Drawn only while the playing track has a jam
/// map that fits it (`AppModel.jamStart`), and then for the whole track: going
/// back to the turn is as useful as skipping ahead to it, and a button that
/// vanished mid-song would have to read the playback clock to know when.
///
/// It appears after the track starts (the map is fetched, the length has to be
/// known), so hosts must give it room that doesn't change their height: an
/// overlay on the clocks (`jumpToJamOverlay`), or a row something else holds open.
struct JumpToJamButton: View {
    static let title = "Jump to the Jam"
    static let help = "Measured from an audience recording"

    @Environment(AppModel.self) private var app

    var body: some View {
        if app.jamStart != nil {
            HapticButton(.transportStep) { app.jumpToJam() } label: {
                Text(Self.title)
            }
            // A tooltip on the Mac, the VoiceOver hint on iPhone.
            .help(Self.help)
            .accessibilityLabel(Self.title)
        }
    }
}

extension View {
    /// The button centered on a scrubber's clock line, between elapsed and
    /// remaining. An overlay, so the line keeps its height either way.
    func jumpToJamOverlay() -> some View {
        overlay { JumpToJamButton().buttonStyle(ClockLineButtonStyle()) }
    }
}

/// Bare snow text at the clocks' scale, with a taller hit area than it draws.
private struct ClockLineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ClockLineButtonBody(configuration: configuration)
    }
}

/// A view, so it can read the theme (as `YetiButtonStyles` does).
private struct ClockLineButtonBody: View {
    @Environment(\.theme) private var theme

    let configuration: ButtonStyleConfiguration

    var body: some View {
        configuration.label
            .font(theme.type.body(12).weight(.semibold))
            .foregroundStyle(theme.palette.textPrimary)
            .lineLimit(1)
            .fixedSize()
            .foilFocusOutline(Capsule())
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
