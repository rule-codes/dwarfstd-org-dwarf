extension Dwarfstd.DWARF.Line {
    /// A row of the line number matrix: the state of the line program each time it appends one.
    public struct Row: Sendable, Hashable {
        /// The address of the instruction, as the program sets it; in a relocatable object that is before relocation.
        public let address: UInt64
        /// The index of the source file in the program's `files`.
        public let file: UInt64
        /// The source line, counted from 1; 0 when no line can be attributed.
        public let line: UInt64
        /// The column, counted from 1; 0 for the start of the line.
        public let column: UInt64
        /// Whether the instruction is a recommended breakpoint location (`is_stmt`).
        public let isStatement: Bool
        /// Whether this row ends a sequence: its address is the first one after the sequence (`end_sequence`).
        public let isSequenceEnd: Bool

        public init(address: UInt64, file: UInt64, line: UInt64, column: UInt64, isStatement: Bool, isSequenceEnd: Bool) {
            self.address = address
            self.file = file
            self.line = line
            self.column = column
            self.isStatement = isStatement
            self.isSequenceEnd = isSequenceEnd
        }
    }
}
