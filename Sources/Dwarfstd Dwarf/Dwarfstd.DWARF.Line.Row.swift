extension Dwarfstd.DWARF.Line {
    @frozen public struct Row: Hashable {
        public let address: UInt64
        public let file: UInt64
        public let line: UInt64
        public let column: UInt64
        public let isSequenceEnd: Bool

        public init(address: UInt64, file: UInt64, line: UInt64, column: UInt64, isSequenceEnd: Bool) {
            self.address = address
            self.file = file
            self.line = line
            self.column = column
            self.isSequenceEnd = isSequenceEnd
        }
    }
}
