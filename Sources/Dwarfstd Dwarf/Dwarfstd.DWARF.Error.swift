extension Dwarfstd.DWARF {
    public enum Error: Swift.Error, Sendable, Hashable {
        /// The bytes end before a structure they describe.
        case truncated
        /// A line program of a version this reader does not know; versions 2 to 5 are read.
        case version(UInt16)
        /// An attribute form a line program header may not use, or that needs a section this reader is not given.
        case form(UInt64)
        /// A unit length in the range DWARF reserves, `0xFFFFFFF0` to `0xFFFFFFFE`.
        case length(UInt32)
        /// A line program header whose `line_range` is 0, which no special opcode can divide by.
        case range
    }
}
