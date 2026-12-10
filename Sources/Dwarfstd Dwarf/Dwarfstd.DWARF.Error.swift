extension Dwarfstd.DWARF {
    @frozen public enum Error: Swift.Error, Hashable {
        case truncated
        case version(UInt16)
        case form(UInt64)
        case length(UInt32)
        case range
    }
}
