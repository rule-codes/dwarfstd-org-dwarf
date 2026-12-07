extension Dwarfstd.DWARF.Line {
    /// The state machine registers of section 6.2.2, and the rows it has appended.
    internal struct Machine {
        let header: Header
        var address: UInt64 = 0
        var file: UInt64 = 1
        var line: UInt64 = 1
        var column: UInt64 = 0
        var isStatement: Bool
        var rows: [Row] = []

        init(_ header: Header) {
            self.header = header
            self.isStatement = header.defaultIsStatement
        }
    }
}

extension Dwarfstd.DWARF.Line.Machine {
    mutating func append(isSequenceEnd: Bool = false) {
        rows.append(
            Dwarfstd.DWARF.Line.Row(
                address: address,
                file: file,
                line: line,
                column: column,
                isStatement: isStatement,
                isSequenceEnd: isSequenceEnd
            )
        )
    }

    mutating func reset() {
        address = 0
        file = 1
        line = 1
        column = 0
        isStatement = header.defaultIsStatement
    }

    mutating func advance(operations: UInt64) {
        address &+= operations &* UInt64(header.minimumInstructionLength)
    }

    /// Runs the opcodes from the reader's position to its end.
    mutating func run(
        _ reader: inout Dwarfstd.DWARF.Reader,
        files: inout [Dwarfstd.DWARF.Line.File]
    ) throws(Dwarfstd.DWARF.Error) {
        while reader.remaining > 0 {
            let opcode = try reader.byte()
            if opcode >= header.opcodeBase {
                let adjusted = opcode - header.opcodeBase
                advance(operations: UInt64(adjusted / header.lineRange))
                line &+= UInt64(bitPattern: Int64(header.lineBase) + Int64(adjusted % header.lineRange))
                append()
            } else if opcode == 0 {
                try extended(&reader, files: &files)
            } else {
                try standard(opcode, &reader)
            }
        }
    }

    private mutating func standard(_ opcode: UInt8, _ reader: inout Dwarfstd.DWARF.Reader) throws(Dwarfstd.DWARF.Error) {
        switch opcode {
        case 1:
            append()

        case 2:
            advance(operations: try reader.unsigned())

        case 3:
            line &+= UInt64(bitPattern: try reader.signed())

        case 4:
            file = try reader.unsigned()

        case 5:
            column = try reader.unsigned()

        case 6:
            isStatement.toggle()

        case 8:
            advance(operations: UInt64((255 - header.opcodeBase) / header.lineRange))

        case 9:
            address &+= try reader.integer(width: 2)

        case 7, 10, 11:
            break

        default:
            let index = Int(opcode) - 1
            let operands = index < header.operands.count ? header.operands[index] : 0
            _ = try (0..<operands).map { _ throws(Dwarfstd.DWARF.Error) in try reader.unsigned() }
        }
    }

    private mutating func extended(
        _ reader: inout Dwarfstd.DWARF.Reader,
        files: inout [Dwarfstd.DWARF.Line.File]
    ) throws(Dwarfstd.DWARF.Error) {
        let length = try reader.unsigned()
        guard length <= UInt64(reader.remaining) else { throw .truncated }
        guard length > 0 else { return }
        let next = reader.position + Int(length)
        switch try reader.byte() {
        case 1:
            append(isSequenceEnd: true)
            reset()

        case 2:
            address = try reader.integer(width: Int(length) - 1)

        case 3:
            let name = try reader.string()
            files.append(Dwarfstd.DWARF.Line.File(name: name, directory: try reader.unsigned()))

        default:
            break
        }
        reader.position = next
    }
}
