/// Bands written short: "king gizz hordern", "philandfriends", "1959 03 28 blue note chicago ellington".
extension Gazetteer {
    private static let small: Set<String> = ["the", "and", "a", "of", "y", "e", "und", "et"]
    private static func plain(_ k: String) -> [String] { k.split(separator: " ").map(String.init).filter { !small.contains($0) } }

    /// By the first three letters: the words of every name of two words or more.
    private static let long: [String: [(words: [String], name: String)]] = {
        var out: [String: [(words: [String], name: String)]] = [:]
        for (k, n, common) in allBands where !common {
            let w = plain(k)
            guard w.count > 1, w[0].utf8.count > 2 else { continue }
            out[String(w[0].prefix(3)), default: []].append((w, n))
        }
        return out
    }()

    /// The one band whose name the first words begin: "amyl + sniffers", "king gizz". Two words at least, and eight letters.
    static func clipped(_ s: String) -> String? {
        let w = Array(plain(foldKey(s)).prefix(6))
        guard w.count > 1, w[0].utf8.count > 2 else { return nil }
        var best = 0, found: Set<String> = []
        for (n, name) in long[String(w[0].prefix(3))] ?? [] {
            var letters = 0, used = 0
            for (a, b) in zip(w, n) {
                guard a == b || a.utf8.count > 3 && b.hasPrefix(a) else { break }
                letters += a.utf8.count; used += 1
            }
            guard used > 1, letters > 7, letters >= best else { continue }
            if letters > best { best = letters; found = [] }
            found.insert(name)
        }
        return found.count == 1 ? found.first : nil
    }

    private static let runTogether: [String: String] = {
        var out: [String: String] = [:], twice: Set<String> = []
        for (k, n, _) in allBands where k.utf8.contains(32) {
            for j in [k.split(separator: " ").joined(), plain(k).joined()] where j.utf8.count > 7 {
                if let o = out[j], o != n { twice.insert(j) }
                out[j] = n
            }
        }
        for t in twice { out[t] = nil }
        return out
    }()
    /// "philandfriends", "builttospill"
    static func joined(_ s: String) -> String? { runTogether[foldKey(s)] }

    private static let surnames: [String: String] = {
        var out: [String: String] = [:], twice: Set<String> = []
        for (k, n, common) in allBands where !common {
            let w = k.split(separator: " ")
            guard w.count == 2, w[1].utf8.count > 3, !k.hasPrefix("the ") else { continue }
            let l = String(w[1])
            if let o = out[l], o != n { twice.insert(l) }
            out[l] = n
        }
        for t in twice { out[t] = nil }
        return out
    }()
    /// The one two-word name that ends so.
    static func surname(_ w: String) -> String? { band(w) == nil && !hasVenueWord([w]) && !isBuilding(w) && !isCity(w) && region(w) == nil ? surnames[w] : nil }
}
