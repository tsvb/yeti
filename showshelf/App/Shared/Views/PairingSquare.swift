import CoreImage.CIFilterBuiltins
import SwiftUI

/// The pairing code as a square to scan, always dark on white so a camera can read it in dark mode too.
struct PairingSquare: View {
    var payload: String

    var body: some View {
        if let image = Self.image(payload) {
            Image(decorative: image, scale: 1)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .padding(12)
                .background(.white, in: .rect(cornerRadius: 8))
                .accessibilityElement()
                .accessibilityLabel("Pairing code to scan with your iPhone")
        }
    }

    static func image(_ payload: String) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(payload.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        return CIContext().createCGImage(output, from: output.extent)
    }
}
