/// A stretch of a file, in frames of the file's own sample rate.
public struct FrameRange: Sendable, Hashable {
    public var firstFrame: Int64, frameCount: Int64
    public init(firstFrame: Int64, frameCount: Int64) { self.firstFrame = firstFrame; self.frameCount = frameCount }
    public var end: Int64 { firstFrame + frameCount }
}

/// Which frames of a decoder's output are music. MP3 and AAC encoders pad both ends; playing the padding is the gap.
public enum GaplessTrim {
    /// An MP3 decoder's output runs 528 + 1 samples late, on top of the encoder's own delay. AAC has no such extra:
    /// its priming count already covers both ends.
    public static let mp3DecoderDelay: Int64 = 529

    /// For a decoder that trims nothing and puts out `decodedFrames`. Without the encoder's counts nothing is cut:
    /// guessing would cut music.
    public static func range(for info: AudioInfo, untrimmedFrames decodedFrames: Int64) -> FrameRange {
        let all = FrameRange(firstFrame: 0, frameCount: max(0, decodedFrames))
        guard info.encoderDelay != nil || info.encoderPadding != nil, let frames = info.frames, frames > 0 else { return all }
        let first = Int64(info.encoderDelay ?? 0) + (info.codec == .mp3 ? mp3DecoderDelay : 0)
        guard first < decodedFrames else { return all }
        return FrameRange(firstFrame: first, frameCount: min(frames, decodedFrames - first))
    }

    /// For a decoder that may already have trimmed, judged by the length it reports.
    ///
    /// ASSUMPTION, to be confirmed on a Mac by the audio tests: `AVAudioFile` honors an MP3's LAME counts (with the 529)
    /// and an M4A's iTunSMPB or edit list, so its `length` equals `AudioInfo.frames` and nothing is left to cut. If a
    /// system version doesn't, its length is longer by the delay and padding, and this cuts them instead.
    public static func range(for info: AudioInfo, decoderFrames: Int64) -> FrameRange {
        let all = FrameRange(firstFrame: 0, frameCount: max(0, decoderFrames))
        guard let frames = info.frames, info.encoderDelay != nil || info.encoderPadding != nil else { return all }
        let added = Int64(info.encoderDelay ?? 0) + Int64(info.encoderPadding ?? 0)
        let extra = decoderFrames - frames
        // Nearer to the trimmed length than the raw one: already done. Raw MP3 output can hold one more frame, the
        // silent one that carries the counts, so anything at or beyond half the padding reads as raw.
        guard added > 0, extra * 2 >= added else { return all }
        var out = range(for: info, untrimmedFrames: decoderFrames)
        if info.codec == .mp3, extra - added >= 576 {
            // The information frame was decoded as audio, ahead of everything else.
            let shift = extra - added >= 1152 ? Int64(1152) : 576
            out.firstFrame = min(out.firstFrame + shift, decoderFrames)
            out.frameCount = min(frames, decoderFrames - out.firstFrame)
        }
        return out
    }

    /// Cuts one file into songs. Each piece ends exactly where the next begins, so nothing is lost or played twice.
    /// The first piece starts at the first song's start; starts that go backward or past the end give empty pieces.
    public static func split(_ whole: FrameRange, startSeconds: [Double], sampleRate: Double) -> [FrameRange] {
        var cuts = startSeconds.map { s -> Int64 in
            guard s > 0, sampleRate > 0 else { return whole.firstFrame }
            return whole.firstFrame + min(whole.frameCount, nearest(s * sampleRate))
        }
        for i in cuts.indices.dropFirst() where cuts[i] < cuts[i - 1] { cuts[i] = cuts[i - 1] }
        cuts.append(whole.end)
        return cuts.indices.dropLast().map { FrameRange(firstFrame: cuts[$0], frameCount: cuts[$0 + 1] - cuts[$0]) }
    }
}
