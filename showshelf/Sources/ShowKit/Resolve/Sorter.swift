/// The engine's front door.
public enum Sorter {
    public static func sort(_ files: [InputFile]) -> SortResult {
        SortResult(loose: files.filter { $0.audio != nil }.map(\.path))
    }
}
