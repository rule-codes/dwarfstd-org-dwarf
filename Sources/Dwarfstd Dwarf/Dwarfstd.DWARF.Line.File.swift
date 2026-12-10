extension Dwarfstd.DWARF.Line {
    @frozen public struct File: Hashable {
        public let name: String
        public let directory: UInt64

        public init(name: String, directory: UInt64) {
            self.name = name
            self.directory = directory
        }
    }
}
