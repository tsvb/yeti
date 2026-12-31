/// Names for files on the phone. The Mac's paths are treated as hostile text: whatever they hold, the result is a
/// short relative path that stays inside its folder and clashes with no other file of the show.
public enum SyncNames {
    static let fileBytes = 180, folderBytes = 100, folders = 3

    /// Same order and count as `paths`. The same input always gives the same names, so a copy can be resumed.
    public static func localPaths(for paths: [String]) -> [String] {
        var split = paths.map { path -> [String] in
            // By scalar, as the file system does: a slash with a combining mark after it is still a slash.
            let parts = path.unicodeScalars.split(separator: "/", omittingEmptySubsequences: true).map { String($0) }
            guard let file = parts.last else { return ["file"] }
            return parts.dropLast().map { safeName($0, limit: folderBytes) } + [safeName(file, limit: fileBytes)]
        }
        // Drop the folders above the show, but keep its own: "gd77-05-08.sbd" is worth reading.
        var shared = split.map { Array($0.dropLast()) }.reduce(nil as [String]?) { a, b in
            guard let a else { return b }
            return zip(a, b).prefix { $0 == $1 }.map(\.0)
        } ?? []
        if !shared.isEmpty { shared.removeLast() }
        for i in split.indices {
            split[i].removeFirst(shared.count)
            if split[i].count > folders + 1 { split[i] = Array(split[i].suffix(folders + 1)) }
        }

        var taken = Set<String>()
        for parts in split {
            for depth in 1..<max(1, parts.count) { taken.insert(fold(parts.prefix(depth).joined(separator: "/"))) }
        }
        var next: [String: Int] = [:]
        return split.map { parts in
            let folder = parts.dropLast().map { $0 + "/" }.joined()
            let (stem, ending) = splitEnding(parts[parts.count - 1])
            let base = fold(folder + stem + ending)
            var candidate = folder + stem + ending, n = next[base] ?? 2
            while !taken.insert(fold(candidate)).inserted { candidate = "\(folder)\(stem) (\(n))\(ending)"; n += 1 }
            next[base] = n
            return candidate
        }
    }

    /// The folder for one show: letters and digits only, whatever its id holds.
    public static func key(for id: String) -> String {
        func fnv(_ start: UInt64) -> UInt64 { id.utf8.reduce(start) { ($0 ^ UInt64($1)) &* 0x100_0000_01B3 } }
        func pad(_ n: UInt64) -> String { let s = String(n, radix: 16); return String(repeating: "0", count: 16 - s.count) + s }
        return "show-" + pad(fnv(0xCBF2_9CE4_8422_2325)) + pad(fnv(0x9E37_79B9_7F4A_7C15))
    }

    public static func hex(_ bytes: [UInt8]) -> String {
        let digits = Array("0123456789abcdef")
        return String(bytes.flatMap { [digits[Int($0 >> 4)], digits[Int($0 & 15)]] })
    }

    static func safeName(_ raw: String, limit: Int) -> String {
        var kept = String.UnicodeScalarView()
        for scalar in raw.unicodeScalars {
            switch scalar {
            case "/", "\\", ":", "\0": kept.append("_"); continue
            case "\u{200D}": kept.append(scalar); continue // joins emoji
            default: break
            }
            switch scalar.properties.generalCategory {
            case .control, .surrogate, .unassigned, .privateUse, .lineSeparator, .paragraphSeparator: kept.append("_")
            case .format: break // invisible: bidi overrides, zero-width marks
            default: kept.append(scalar)
            }
        }
        func isEdge(_ s: Unicode.Scalar) -> Bool { s == "." || s.properties.isWhitespace }
        // A leading dot hides a file, ".." climbs out, and a leading mark would attach itself to the slash before it.
        let start = kept.firstIndex { !isEdge($0) && !$0.properties.isGraphemeExtend && $0.properties.generalCategory != .spacingMark && $0 != "\u{200D}" }
        let end = kept.lastIndex { !isEdge($0) }
        guard let start, let end, start <= end else { return "file" }
        let name = String(kept[start...end])
        guard name.utf8.count > limit else { return name }
        let (stem, ending) = splitEnding(name)
        return stem.clipped(utf8: limit - ending.utf8.count) + ending
    }

    /// ("01 Song", ".flac"). An ending is up to 8 plain letters or digits.
    static func splitEnding(_ name: String) -> (String, String) {
        guard let dot = name.unicodeScalars.lastIndex(of: "."), dot != name.unicodeScalars.startIndex else { return (name, "") }
        let ending = name.unicodeScalars[name.unicodeScalars.index(after: dot)...]
        guard (1...8).contains(ending.count), ending.allSatisfy({ $0.isASCII && ($0.properties.isAlphabetic || $0.properties.numericType != nil) })
        else { return (name, "") }
        return (String(name.unicodeScalars[..<dot]), "." + String(ending))
    }

    /// Equal for names a file system might treat as one. Swift compares strings by canonical equivalence, which
    /// covers the two ways to write "é"; going up then down covers case, including "ß" and long s.
    static func fold(_ name: String) -> String { name.uppercased().lowercased() }
}
