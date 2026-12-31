import Foundation
#if canImport(Accelerate)
import Accelerate
#endif

/// Streaming windowed-sinc sample-rate conversion. Ours rather than `AVAudioConverter` because a join needs exact
/// control: output frame n always stands at input time n·in/out, one instance runs on across songs that share a rate,
/// and since it is a value, a copy taken at a song's end lets the song after it be swapped for another.
struct StereoResampler: Sendable {
    let inputRate: Int
    private let up: Int64, down: Int64
    private let half: Int
    private let phases: Int
    private let table: [Float]
    private var left: [Float] = [], right: [Float] = []
    /// Input index of `left[0]`; negative while it holds the made-up samples before the start.
    private var base: Int64 = 0
    private var isStarted = false
    private(set) var inputCount: Int64 = 0
    private(set) var outputCount: Int64 = 0

    init(from input: Double, to output: Double) {
        inputRate = Int(input.rounded())
        let a = max(1, inputRate), b = max(1, Int(output.rounded()))
        var x = a, y = b
        while y != 0 { (x, y) = (y, x % y) }
        up = Int64(b / x); down = Int64(a / x)
        // Below the lower of the two Nyquist limits; 100 dB down in the stop band.
        let scale = min(1, Double(b) / Double(a))
        let cutoff = 0.95 * scale
        half = Int((64 / scale).rounded(.up))
        phases = Int(min(up, 1024))
        table = Self.makeTable(phases: phases, half: half, cutoff: cutoff)
    }

    /// Output frames that cover `input` frames.
    func outputFrames(for input: Int64) -> Int64 { (input * up + down - 1) / down }

    mutating func push(_ l: [Float], _ r: [Float], into outL: inout [Float], _ outR: inout [Float]) {
        left += l; right += r
        inputCount += Int64(l.count)
        if !isStarted {
            guard inputCount > Int64(half) else { return }
            start()
        }
        run(into: &outL, &outR)
    }

    /// No more input follows: produce the rest, so that the output is exactly `outputFrames(for: inputCount)` long.
    mutating func finish(into outL: inout [Float], _ outR: inout [Float]) {
        guard inputCount > 0 else { return }
        if !isStarted { start() }
        // Mirrored through the last sample: no step at the edge, unlike silence.
        Self.extend(&left, by: half); Self.extend(&right, by: half)
        run(into: &outL, &outR, limit: outputFrames(for: inputCount))
        left = []; right = []
    }

    private mutating func start() {
        isStarted = true
        left = Self.mirrorHead(left, half) + left
        right = Self.mirrorHead(right, half) + right
        base = -Int64(half)
    }

    private static func mirrorHead(_ x: [Float], _ n: Int) -> [Float] {
        (0..<n).map { 2 * x[0] - x[min(n - $0, x.count - 1)] }
    }

    private static func extend(_ x: inout [Float], by n: Int) {
        let last = x.count - 1, edge = x[last]
        for k in 1...n { x.append(2 * edge - x[max(last - k, 0)]) }
    }

    private mutating func run(into outL: inout [Float], _ outR: inout [Float], limit: Int64 = .max) {
        let taps = 2 * half, available = Int64(left.count)
        left.withUnsafeBufferPointer { l in
            right.withUnsafeBufferPointer { r in
                table.withUnsafeBufferPointer { h in
                    while outputCount < limit {
                        let at = outputCount * down
                        let first = Int(at / up - Int64(half) + 1 - base)
                        guard Int64(first + taps) <= available else { break }
                        let rest = at % up
                        if Int64(phases) == up {
                            let row = h.baseAddress! + Int(rest) * taps
                            outL.append(Self.dot(l.baseAddress! + first, row, taps))
                            outR.append(Self.dot(r.baseAddress! + first, row, taps))
                        } else {
                            let p = Double(rest) * Double(phases) / Double(up), j = Int(p), f = Float(p - Double(j))
                            let row = h.baseAddress! + j * taps, next = row + taps
                            outL.append(Self.dot(l.baseAddress! + first, row, taps) * (1 - f) + Self.dot(l.baseAddress! + first, next, taps) * f)
                            outR.append(Self.dot(r.baseAddress! + first, row, taps) * (1 - f) + Self.dot(r.baseAddress! + first, next, taps) * f)
                        }
                        outputCount += 1
                    }
                }
            }
        }
        let used = Int(min(max(outputCount * down / up - Int64(half) + 1 - base, 0), available))
        left.removeFirst(used); right.removeFirst(used)
        base += Int64(used)
    }

    private static func dot(_ a: UnsafePointer<Float>, _ b: UnsafePointer<Float>, _ n: Int) -> Float {
        var sum: Float = 0
        #if canImport(Accelerate)
        vDSP_dotpr(a, 1, b, 1, &sum, vDSP_Length(n))
        #else
        for i in 0..<n { sum += a[i] * b[i] }
        #endif
        return sum
    }

    /// `phases + 1` rows of `2 * half` taps; the extra row lets neighbors be interpolated for awkward ratios.
    private static func makeTable(phases: Int, half: Int, cutoff: Double) -> [Float] {
        func bessel(_ x: Double) -> Double {
            var sum = 1.0, term = 1.0, k = 1.0
            while term > 1e-12 * sum { term *= (x / (2 * k)) * (x / (2 * k)); sum += term; k += 1 }
            return sum
        }
        let beta = 10.0, scale = 1 / bessel(beta)
        var rows: [Float] = []
        rows.reserveCapacity((phases + 1) * 2 * half)
        for p in 0...phases {
            let frac = Double(p) / Double(phases)
            var row = (0..<2 * half).map { k -> Double in
                let t = Double(k - half + 1) - frac
                let w = 1 - (t / Double(half)) * (t / Double(half))
                guard w > 0 else { return 0 }
                let s = t == 0 ? cutoff : sin(.pi * cutoff * t) / (.pi * t)
                return s * bessel(beta * w.squareRoot()) * scale
            }
            // Every phase passes a steady level unchanged.
            let sum = row.reduce(0, +)
            row = row.map { $0 / sum }
            rows += row.map(Float.init)
        }
        return rows
    }
}
