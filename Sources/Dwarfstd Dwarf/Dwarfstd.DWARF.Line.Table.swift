extension Dwarfstd.DWARF.Line {
    /// Reads the directory and file name tables of a version 5 header, which describe their own entries as pairs
    /// of a content type and a form (section 6.2.4.1).
    internal struct Table {
        let offsetSize: Int
        let lineStrings: [UInt8]
        let strings: [UInt8]
    }
}

extension Dwarfstd.DWARF.Line.Table {
    /// One table: its entry format, its count and its entries. An entry's `DW_LNCT_path` is its name and its
    /// `DW_LNCT_directory_index` its directory; other content is read and dropped.
    func entries(_ reader: inout Dwarfstd.DWARF.Reader) throws(Dwarfstd.DWARF.Error) -> [Dwarfstd.DWARF.Line.File] {
        let formatCount = Int(try reader.byte())
        var format: [(content: UInt64, form: UInt64)] = []
        while format.count < formatCount {
            format.append((try reader.unsigned(), try reader.unsigned()))
        }
        let count = try reader.count()
        guard !format.isEmpty || count == 0 else { throw .truncated }
        var entries: [Dwarfstd.DWARF.Line.File] = []
        entries.reserveCapacity(count)
        while entries.count < count {
            var name = ""
            var directory: UInt64 = 0
            for (content, form) in format {
                switch (content, try value(form, &reader)) {
                case (1, .string(let string)): name = string
                case (2, .number(let number)): directory = number
                default: break
                }
            }
            entries.append(Dwarfstd.DWARF.Line.File(name: name, directory: directory))
        }
        return entries
    }

    private enum Value {
        case string(String)
        case number(UInt64)
        case other
    }

    private func value(_ form: UInt64, _ reader: inout Dwarfstd.DWARF.Reader) throws(Dwarfstd.DWARF.Error) -> Value {
        switch form {
        case 0x08: return .string(try reader.string())
        case 0x1F: return .string(try Dwarfstd.DWARF.Reader.string(in: lineStrings, at: try reader.integer(width: offsetSize)))
        case 0x0E: return .string(try Dwarfstd.DWARF.Reader.string(in: strings, at: try reader.integer(width: offsetSize)))
        case 0x0B: return .number(try reader.integer(width: 1))
        case 0x05: return .number(try reader.integer(width: 2))
        case 0x06: return .number(try reader.integer(width: 4))
        case 0x07: return .number(try reader.integer(width: 8))
        case 0x0F: return .number(try reader.unsigned())
        case 0x0D: return .number(UInt64(bitPattern: try reader.signed()))
        case 0x1E: try reader.skip(16)
        case 0x0A: try reader.skip(Int(try reader.integer(width: 1)))
        case 0x03: try reader.skip(Int(try reader.integer(width: 2)))
        case 0x04: try reader.skip(Int(try reader.integer(width: 4)))

        case 0x09:
            let length = try reader.unsigned()
            guard length <= UInt64(reader.remaining) else { throw .truncated }
            try reader.skip(Int(length))

        default: throw .form(form)
        }
        return .other
    }
}
