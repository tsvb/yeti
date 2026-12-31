import Foundation
import ShowKit

/// Made-up cases for `score-corpus`. Text files are written as "textString" (UTF-8) or "textBase64".
struct Corpus: Decodable {
    struct Case: Decodable { var name: String; var files: [File]; var answer: AnswerSheet }
    struct File: Decodable {
        var input: InputFile
        private enum Keys: String, CodingKey { case path, size, audio, text, textString, textBase64 }
        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: Keys.self)
            input = InputFile(path: try c.decode(String.self, forKey: .path), size: try c.decode(Int64.self, forKey: .size),
                              audio: try c.decodeIfPresent(AudioInfo.self, forKey: .audio), text: try c.decodeIfPresent([UInt8].self, forKey: .text))
            if let s = try c.decodeIfPresent(String.self, forKey: .textString) { input.text = Array(s.utf8) }
            if let s = try c.decodeIfPresent(String.self, forKey: .textBase64) {
                guard let d = Data(base64Encoded: s) else { throw DecodingError.dataCorruptedError(forKey: .textBase64, in: c, debugDescription: "not base64") }
                input.text = [UInt8](d)
            }
        }
    }
    var cases: [Case]
}
