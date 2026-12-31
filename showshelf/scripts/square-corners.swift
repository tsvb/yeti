// Fills the black corners macOS leaves outside a window's rounded ones, for the App Store's Mac pictures.
// Usage: swift square-corners.swift picture.png [...]. Changes the files in place.
import CoreGraphics
import Foundation
import ImageIO

for path in CommandLine.arguments.dropFirst() {
    let url = URL(fileURLWithPath: path) as CFURL
    guard let source = CGImageSourceCreateWithURL(url, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
          let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { fatalError("Cannot read \(path)") }
    let width = image.width, height = image.height
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    let pixels = context.data!.bindMemory(to: UInt32.self, capacity: width * height)
    func isBlack(_ x: Int, _ y: Int) -> Bool { pixels[y * width + x] & 0x00FF_FFFF == 0 }
    for (right, bottom) in [(false, false), (true, false), (false, true), (true, true)] {
        func at(_ x: Int, _ y: Int) -> Int { (bottom ? height - 1 - y : y) * width + (right ? width - 1 - x : x) }
        // The black run along the edge is as long as the corner's radius.
        let radius = (0..<60).first { !isBlack(right ? width - 1 - $0 : $0, bottom ? height - 1 : 0) } ?? 60
        guard radius > 2, radius < 60 else { continue }
        let center = Double(radius), inside = center - 3
        for y in 0..<radius {
            for x in 0..<radius {
                let dx = Double(x) - center, dy = Double(y) - center, distance = (dx * dx + dy * dy).squareRoot()
                guard distance > inside else { continue }
                pixels[at(x, y)] = pixels[at(Int((center + dx * inside / distance).rounded()), Int((center + dy * inside / distance).rounded()))]
            }
        }
    }
    guard let output = CGImageDestinationCreateWithURL(url, "public.png" as CFString, 1, nil) else { fatalError("Cannot write \(path)") }
    CGImageDestinationAddImage(output, context.makeImage()!, nil)
    guard CGImageDestinationFinalize(output) else { fatalError("Cannot write \(path)") }
}
