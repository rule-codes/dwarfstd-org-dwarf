extension Dwarfstd.DWARF.Line {
    internal struct Header {
        let version: UInt16
        let minimumInstructionLength: UInt8
        let lineBase: Int8
        let lineRange: UInt8
        let opcodeBase: UInt8
        let operands: [UInt8]
    }
}
