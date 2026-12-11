extension Dwarfstd.DWARF {
    internal struct Reader {
        let bytes: [UInt8]
        var position: Int
        var end: Int

        init(_ bytes: [UInt8], at position: Int = 0) {
            self.bytes = bytes
            self.position = position
            self.end = bytes.count
        }
    }
}

extension Dwarfstd.DWARF.Reader {
    var remaining: Int { end - position }

    mutating func skip(_ count: Int) throws(Dwarfstd.DWARF.Error) {
        guard count >= 0, count <= remaining else { throw .truncated }
        position += count
    }

    mutating func byte() throws(Dwarfstd.DWARF.Error) -> UInt8 {
        guard position < end else { throw .truncated }
        defer { position += 1 }
        return bytes[position]
    }

    mutating func integer(width: Int) throws(Dwarfstd.DWARF.Error) -> UInt64 {
        guard width >= 0, width <= remaining else { throw .truncated }
        let low = bytes[position..<(position + min(width, 8))]
        position += width
        return low.reversed().reduce(0) { value, byte in value << 8 | UInt64(byte) }
    }

    mutating func unsigned() throws(Dwarfstd.DWARF.Error) -> UInt64 {
        var value: UInt64 = 0
        var shift: UInt64 = 0
        while true {
            let byte = try byte()
            if shift < 64 { value |= UInt64(byte & 0x7F) << shift }
            shift += 7
            if byte & 0x80 == 0 { return value }
        }
    }

    mutating func signed() throws(Dwarfstd.DWARF.Error) -> Int64 {
        var value: UInt64 = 0
        var shift: UInt64 = 0
        while true {
            let byte = try byte()
            if shift < 64 { value |= UInt64(byte & 0x7F) << shift }
            shift += 7
            if byte & 0x80 == 0 {
                if shift < 64, byte & 0x40 != 0 { value |= ~0 << shift }
                return Int64(bitPattern: value)
            }
        }
    }

    mutating func string() throws(Dwarfstd.DWARF.Error) -> String {
        let slice = bytes[position..<end]
        guard let zero = slice.firstIndex(of: 0) else { throw .truncated }
        defer { position = zero + 1 }
        return String(decoding: slice[..<zero], as: UTF8.self)
    }

    func stringLength() -> Int? {
        bytes[position..<end].firstIndex(of: 0).map { $0 - position }
    }

    mutating func count() throws(Dwarfstd.DWARF.Error) -> Int {
        let count = try unsigned()
        guard count <= UInt64(remaining) else { throw .truncated }
        return Int(count)
    }

    static func string(in table: [UInt8], at offset: UInt64) throws(Dwarfstd.DWARF.Error) -> String {
        guard offset < UInt64(table.count) else { throw .truncated }
        var reader = Dwarfstd.DWARF.Reader(table, at: Int(offset))
        return try reader.string()
    }
}
