import ShowKit

/// Just enough JSON writing for the page; there is no Foundation here.
struct JSONText {
    private(set) var bytes: [UInt8] = []
    mutating func raw(_ s: StaticString) { s.withUTF8Buffer { bytes.append(contentsOf: $0) } }
    mutating func number(_ n: Double) { bytes.append(contentsOf: (n.isFinite ? "\(n)" : "null").utf8) }
    mutating func number(_ n: Int) { bytes.append(contentsOf: "\(n)".utf8) }
    mutating func string(_ s: String?) {
        guard let s else { raw("null"); return }
        let hex = Array("0123456789abcdef".utf8)
        bytes.append(0x22)
        for b in s.utf8 {
            switch b {
            case 0x22, 0x5C: bytes += [0x5C, b]
            case 0..<0x20: bytes += Array("\\u00".utf8) + [hex[Int(b >> 4)], hex[Int(b & 15)]]
            default: bytes.append(b)
            }
        }
        bytes.append(0x22)
    }
    mutating func list<T>(_ items: [T], _ each: (inout Self, T) -> Void) {
        raw("[")
        for (i, item) in items.enumerated() { if i > 0 { raw(",") }; each(&self, item) }
        raw("]")
    }
    mutating func strings(_ items: [String]) { list(items) { $0.string($1) } }
    mutating func finding(_ value: String?, _ certainty: Certainty, _ evidence: [String]) {
        raw("{\"value\":"); string(value); raw(",\"certainty\":"); number(certainty.rawValue)
        raw(",\"evidence\":"); strings(evidence); raw("}")
    }
}

extension JSONText {
    mutating func result(_ r: SortResult) {
        raw("{\"shows\":"); list(r.shows) { $0.show($1) }
        raw(",\"loose\":"); strings(r.loose); raw("}")
    }

    private mutating func show(_ s: SortedShow) {
        raw("{\"id\":"); string(s.id)
        raw(",\"sorted\":"); if s.isSorted { raw("true") } else { raw("false") }
        raw(",\"band\":"); finding(s.band.value, s.band.certainty, s.band.evidence)
        raw(",\"date\":"); finding(s.date.value?.text, s.date.certainty, s.date.evidence)
        raw(",\"showOfDay\":"); string(s.showOfDay)
        let p = s.place.value
        raw(",\"venue\":"); finding(p?.venue, s.place.certainty, s.place.evidence)
        raw(",\"city\":"); string(p?.city); raw(",\"region\":"); string(p?.region); raw(",\"country\":"); string(p?.country)
        raw(",\"order\":"); number(s.order.rawValue)
        raw(",\"source\":{\"kind\":"); string(s.source.kind.rawValue)
        raw(",\"taper\":"); string(s.source.taper); raw(",\"lineage\":"); string(s.source.lineage); raw("}")
        raw(",\"folders\":"); strings(s.folders)
        raw(",\"textFile\":"); string(s.textFile)
        raw(",\"otherSources\":"); strings(s.otherSources)
        raw(",\"duplicates\":"); list(s.duplicates) { j, d in
            j.raw("{\"folder\":"); j.string(d.folder); j.raw(",\"match\":"); j.string(d.match.rawValue)
            j.raw(",\"reason\":"); j.string(d.reason); j.raw(",\"count\":"); j.number(d.files.count); j.raw("}")
        }
        raw(",\"questions\":"); list(s.questions) { j, q in
            j.raw("{\"topic\":"); j.string(q.topic.rawValue); j.raw(",\"text\":"); j.string(q.text)
            j.raw(",\"choices\":"); j.strings(q.choices); j.raw("}")
        }
        raw(",\"tracks\":"); list(s.tracks) { j, t in
            j.raw("{\"n\":"); j.number(t.number)
            let set: String? = switch t.set { case .soundcheck: "Soundcheck"; case .set(let n): "Set \(n)"; case .encore(let n): n > 1 ? "Encore \(n)" : "Encore"; case nil: nil }
            j.raw(",\"set\":"); j.string(set)
            j.raw(",\"title\":"); j.string(t.title.value); j.raw(",\"certainty\":"); j.number(t.title.certainty.rawValue)
            j.raw(",\"segue\":"); if t.segue { j.raw("true") } else { j.raw("false") }
            j.raw(",\"file\":"); j.string(t.file); j.raw(",\"note\":"); j.string(t.note)
            j.raw(",\"start\":"); if let v = t.startSeconds { j.number(v) } else { j.raw("null") }
            j.raw(",\"seconds\":"); if let v = t.seconds { j.number(v) } else { j.raw("null") }
            j.raw("}")
        }
        raw("}")
    }
}
