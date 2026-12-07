extension Dwarfstd.DWARF.Line {
    /// An entry of a line program's file name table.
    public struct File: Sendable, Hashable {
        public let name: String
        /// The index of its directory in the program's `directories`.
        public let directory: UInt64

        public init(name: String, directory: UInt64) {
            self.name = name
            self.directory = directory
        }
    }
}
