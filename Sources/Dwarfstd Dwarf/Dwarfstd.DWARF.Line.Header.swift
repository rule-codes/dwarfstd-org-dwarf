extension Dwarfstd.DWARF.Line {
    /// The fields of a line program header that drive its opcodes (section 6.2.4).
    internal struct Header {
        let version: UInt16
        let minimumInstructionLength: UInt8
        let defaultIsStatement: Bool
        let lineBase: Int8
        let lineRange: UInt8
        let opcodeBase: UInt8
        /// The number of LEB128 operands of each standard opcode, from opcode 1.
        let operands: [UInt8]
    }
}
