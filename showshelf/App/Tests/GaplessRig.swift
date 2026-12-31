import AVFoundation
import Foundation
import os
import Testing
@testable import ShowShelf

typealias Stereo = [[Float]]

/// Drives the app's real engine graph without speakers and keeps everything it says.
final class Rig: Sendable {
    let engine = GaplessEngine(mode: .offline)
    private let log = OSAllocatedUnfairLock<[GaplessEngine.Event]>(initialState: [])
    var events: [GaplessEngine.Event] { log.withLock { $0 } }
    var began: [UUID] { events.compactMap { if case .began(let id, _, _, _) = $0 { id } else { nil } } }
    var isFinished: Bool { events.contains { if case .finished = $0 { true } else { false } } }

    init() { engine.onEvent = { [log] _, event in log.withLock { $0.append(event) } } }

    func load(_ tracks: [EngineTrack], at seconds: Double = 0, generation: Int = 1, playing: Bool = true) {
        engine.load(tracks[0], at: seconds, upcoming: Array(tracks.dropFirst()), isAll: true, generation: generation, playing: playing)
    }

    /// Renders `frames`, or to the end of the queue when nil.
    func render(_ frames: Int? = nil, step: Int = 1024) -> Stereo {
        var out: Stereo = [[], []]
        while frames.map({ out[0].count < $0 }) ?? true {
            guard let part = engine.renderOffline(min(step, frames.map { $0 - out[0].count } ?? step)) else { break }
            out[0] += part[0]; out[1] += part[1]
        }
        return out
    }
}

func track(_ url: URL, start: Double? = nil, seconds: Double? = nil) -> EngineTrack {
    EngineTrack(id: UUID(), url: url, start: start, seconds: seconds)
}

func measure(_ text: String) {
    print("MEASURE: \(text)")
    fflush(stdout)
}

enum Fixture {
    static func folder() throws -> URL {
        let url = URL.temporaryDirectory.appending(path: "gapless-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// One continuous signal: a rising sweep with noise under it, already on `bits`-bit steps so files hold it exactly.
    static func signal(_ frames: Int, rate: Double = 44_100, bits: Int = 16, noise: Double = 0.02) -> Stereo {
        var seed: UInt64 = 42
        func random() -> Double {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(seed >> 33) / Double(1 << 31) * 2 - 1
        }
        let steps = Double(1 << (bits - 1)), total = Double(frames) / rate
        var l: [Float] = [], r: [Float] = []
        for i in 0..<frames {
            let t = Double(i) / rate, phase = 2 * .pi * (110 * t + (5_000 - 110) / total * t * t / 2)
            l.append(Float((steps * (0.45 * sin(phase) + noise * random())).rounded() / steps))
            r.append(Float((steps * (0.45 * sin(phase + 1.1) + noise * random())).rounded() / steps))
        }
        return [l, r]
    }

    static func write(_ s: Stereo, _ range: Range<Int>, to url: URL, _ settings: [String: Any]) throws {
        let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(range.count)))
        buffer.frameLength = AVAudioFrameCount(range.count)
        for c in 0..<2 {
            s[c].withUnsafeBufferPointer { buffer.floatChannelData![c].update(from: $0.baseAddress! + range.lowerBound, count: range.count) }
        }
        try file.write(from: buffer)
    }

    static func pcm(_ bits: Int, rate: Double, bigEndian: Bool = false) -> [String: Any] {
        [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate, AVNumberOfChannelsKey: 2, AVLinearPCMBitDepthKey: bits,
         AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: bigEndian, AVLinearPCMIsNonInterleaved: false]
    }
    static func lossless(_ id: AudioFormatID, _ bits: Int, rate: Double) -> [String: Any] {
        [AVFormatIDKey: id, AVSampleRateKey: rate, AVNumberOfChannelsKey: 2, AVEncoderBitDepthHintKey: bits]
    }
    static func aac(rate: Double) -> [String: Any] {
        [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: rate, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 192_000]
    }

    static func read(_ url: URL) throws -> Stereo {
        let reader = try openReader(url)
        var l: [Float] = [], r: [Float] = []
        while try reader.read(65_536, into: &l, &r) > 0 {}
        return [l, r]
    }

    static func bundled(_ name: String) throws -> URL {
        try #require(Bundle(for: Rig.self).url(forResource: name, withExtension: nil))
    }
}

enum Compare {
    static func worst(_ a: ArraySlice<Float>, _ b: ArraySlice<Float>) -> Float {
        zip(a, b).reduce(0) { max($0, abs($1.0 - $1.1)) }
    }

    /// How many samples `heard` runs late (+) or early (-) against `truth` around `frame`, by least squares.
    static func lag(_ heard: [Float], _ truth: [Float], at frame: Int, window: Int = 1500, reach: Int = 3000) -> Int {
        var best = (error: Float.infinity, lag: 0)
        for lag in -reach...reach {
            let start = frame + lag
            guard start >= 0, start + window <= heard.count, frame + window <= truth.count else { continue }
            var error: Float = 0
            for i in stride(from: 0, to: window, by: 2) {
                let d = heard[start + i] - truth[frame + i]
                error += d * d
                if error >= best.error { break }
            }
            if error < best.error { best = (error, lag) }
        }
        return best.lag
    }

    static func steepest(_ x: ArraySlice<Float>) -> Float {
        zip(x, x.dropFirst()).reduce(0) { max($0, abs($1.1 - $1.0)) }
    }
}
