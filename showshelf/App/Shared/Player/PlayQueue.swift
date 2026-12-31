import Foundation

/// The queue rules, with no audio in them. `items` is always the order the listener sees and hears.
struct PlayQueue: Sendable {
    private(set) var items: [QueueItem] = []
    private(set) var index = 0
    var repeatMode: PlayerModel.RepeatMode = .off
    /// Entry ids in their unshuffled order. nil when shuffle is off.
    private(set) var unshuffled: [UUID]?

    var isShuffled: Bool { unshuffled != nil }
    var current: QueueItem? { items.indices.contains(index) ? items[index] : nil }
    var hasNext: Bool { !items.isEmpty && (index < items.count - 1 || repeatMode == .all) }
    var hasPrevious: Bool { !items.isEmpty && (index > 0 || repeatMode == .all) }

    mutating func replace(_ new: [QueueItem], startAt: Int, shuffled: Bool? = nil) {
        let shuffle = shuffled ?? isShuffled
        items = new
        index = min(max(startAt, 0), max(new.count - 1, 0))
        unshuffled = nil
        if shuffle { setShuffled(true) }
    }

    /// Restores a saved queue exactly, including a shuffled order. `order` holds positions in `items`.
    mutating func restore(_ saved: [QueueItem], index: Int, unshuffled order: [Int]?) {
        items = saved
        self.index = min(max(index, 0), max(saved.count - 1, 0))
        unshuffled = nil
        if let order, order.sorted() == Array(saved.indices) { unshuffled = order.map { saved[$0].id } }
    }

    var unshuffledPositions: [Int]? {
        guard let unshuffled else { return nil }
        let at = Dictionary(uniqueKeysWithValues: items.enumerated().map { ($1.id, $0) })
        return unshuffled.compactMap { at[$0] }
    }

    mutating func append(_ new: [QueueItem]) {
        items += new
        unshuffled? += new.map(\.id)
    }

    mutating func insertNext(_ new: [QueueItem]) {
        let currentID = current?.id
        items.insert(contentsOf: new, at: min(index + 1, items.count))
        if var order = unshuffled {
            let at = currentID.flatMap { order.firstIndex(of: $0) }.map { $0 + 1 } ?? order.count
            order.insert(contentsOf: new.map(\.id), at: at)
            unshuffled = order
        }
    }

    mutating func jump(to i: Int) {
        if items.indices.contains(i) { index = i }
    }

    /// Returns true when the playing entry itself was removed; the cursor is then on whatever slid into its place.
    @discardableResult
    mutating func remove(at i: Int) -> Bool {
        guard items.indices.contains(i) else { return false }
        let id = items.remove(at: i).id
        unshuffled?.removeAll { $0 == id }
        if i < index { index -= 1; return false }
        guard i == index else { return false }
        index = min(index, max(items.count - 1, 0))
        return true
    }

    /// Same meaning as SwiftUI's `onMove`. The playing song keeps playing wherever it lands.
    mutating func move(from source: IndexSet, to destination: Int) {
        guard (0...items.count).contains(destination), source.allSatisfy({ items.indices.contains($0) }) else { return }
        let currentID = current?.id
        let moving = source.map { items[$0] }
        let target = destination - source.count(where: { $0 < destination })
        for i in source.reversed() { items.remove(at: i) }
        items.insert(contentsOf: moving, at: target)
        if let currentID, let at = items.firstIndex(where: { $0.id == currentID }) { index = at }
    }

    mutating func clear() {
        items = []
        index = 0
        if unshuffled != nil { unshuffled = [] }
    }

    /// The current song stays where it is heard: on, it leads and the rest follow at random; off, the old order returns.
    mutating func setShuffled(_ on: Bool) {
        guard on != isShuffled else { return }
        let currentID = current?.id
        if on {
            unshuffled = items.map(\.id)
            guard let now = current else { return }
            var rest = items
            rest.remove(at: index)
            items = [now] + rest.shuffled()
            index = 0
        } else {
            let rank = Dictionary(uniqueKeysWithValues: (unshuffled ?? []).enumerated().map { ($1, $0) })
            unshuffled = nil
            items.sort { rank[$0.id, default: .max] < rank[$1.id, default: .max] }
            index = items.firstIndex { $0.id == currentID } ?? 0
        }
    }

    func next(after i: Int) -> Int? {
        if i + 1 < items.count { return i + 1 }
        return repeatMode == .all && !items.isEmpty ? 0 : nil
    }

    func previous(before i: Int) -> Int? {
        if i > 0 { return i - 1 }
        return repeatMode == .all && !items.isEmpty ? items.count - 1 : nil
    }

    /// What plays by itself after the current song, up to `count` entries, and whether that is all there is.
    func upcoming(_ count: Int) -> (items: [QueueItem], isAll: Bool) {
        guard let now = current else { return ([], true) }
        if repeatMode == .one { return (Array(repeating: now, count: count), false) }
        var result: [QueueItem] = [], i = index
        while result.count < count {
            guard let n = next(after: i) else { return (result, true) }
            result.append(items[n])
            i = n
        }
        return (result, next(after: i) == nil)
    }
}
