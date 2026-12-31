import Testing
@testable import ShowKit

private func info(_ codec: AudioCodec, frames: Int64?, delay: Int? = nil, padding: Int? = nil) -> AudioInfo {
    var i = AudioInfo()
    i.codec = codec; i.sampleRate = 44100; i.frames = frames; i.encoderDelay = delay; i.encoderPadding = padding
    return i
}

@Test func trimRawMP3CountsTheDecodersOwnDelay() {
    // 100 frames of 1152: 576 delay, 1000 music short of the end.
    let i = info(.mp3, frames: 115_200 - 576 - 1000, delay: 576, padding: 1000)
    #expect(GaplessTrim.range(for: i, untrimmedFrames: 115_200) == FrameRange(firstFrame: 1105, frameCount: 113_624))
    #expect(GaplessTrim.range(for: i, decoderFrames: 115_200) == FrameRange(firstFrame: 1105, frameCount: 113_624))
    // Padding shorter than the decoder's delay: the last samples never come out.
    let tight = info(.mp3, frames: 115_200 - 576 - 300, delay: 576, padding: 300)
    #expect(GaplessTrim.range(for: tight, untrimmedFrames: 115_200).end == 115_200)
}

@Test func trimLeavesAnAlreadyTrimmedFileAlone() {
    let mp3 = info(.mp3, frames: 113_624, delay: 576, padding: 1000)
    #expect(GaplessTrim.range(for: mp3, decoderFrames: 113_624) == FrameRange(firstFrame: 0, frameCount: 113_624))
    let aac = info(.aac, frames: 1_000_000, delay: 2112, padding: 458)
    #expect(GaplessTrim.range(for: aac, decoderFrames: 1_000_000).firstFrame == 0)
    #expect(GaplessTrim.range(for: aac, decoderFrames: 1_002_570) == FrameRange(firstFrame: 2112, frameCount: 1_000_000))
}

@Test func trimSkipsAnInformationFrameDecodedAsAudio() {
    let i = info(.mp3, frames: 113_624, delay: 576, padding: 1000)
    #expect(GaplessTrim.range(for: i, decoderFrames: 115_200 + 1152) == FrameRange(firstFrame: 1105 + 1152, frameCount: 113_624))
}

@Test func trimCutsNothingWithoutCounts() {
    #expect(GaplessTrim.range(for: info(.flac, frames: 500), decoderFrames: 500) == FrameRange(firstFrame: 0, frameCount: 500))
    #expect(GaplessTrim.range(for: info(.mp3, frames: 99_000), decoderFrames: 100_224).frameCount == 100_224)
    #expect(GaplessTrim.range(for: info(.mp3, frames: 10, delay: 576, padding: 0), untrimmedFrames: 100).frameCount == 100)
    #expect(GaplessTrim.range(for: info(.mp3, frames: nil, delay: 576), decoderFrames: -5).frameCount == 0)
}

@Test func trimSplitsWithoutLosingAFrame() {
    let whole = FrameRange(firstFrame: 1105, frameCount: 44100 * 600)
    let parts = GaplessTrim.split(whole, startSeconds: [0, 200.0133, 431.5], sampleRate: 44100)
    #expect(parts.count == 3 && parts[0].firstFrame == 1105 && parts[2].end == whole.end)
    for (a, b) in zip(parts, parts.dropFirst()) { #expect(a.end == b.firstFrame) }
    let odd = GaplessTrim.split(whole, startSeconds: [10, 5, 9999, -1], sampleRate: 44100)
    #expect(odd.allSatisfy { $0.frameCount >= 0 && $0.end <= whole.end } && odd[0].frameCount == 0)
    #expect(GaplessTrim.split(whole, startSeconds: [], sampleRate: 44100).isEmpty)
}
