extension Dwarfstd.DWARF {
    /// Little-endian reads from a position in a byte array up to `end`, each checked against it.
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

    /// An unsigned little-endian integer of `width` bytes; of a wider one, its low 8 bytes.
    mutating func integer(width: Int) throws(Dwarfstd.DWARF.Error) -> UInt64 {
        guard width >= 0, width <= remaining else { throw .truncated }
        let low = bytes[position..<(position + min(width, 8))]
        position += width
        return low.reversed().reduce(0) { value, byte in value << 8 | UInt64(byte) }
    }

    /// An unsigned LEB128 number; bits past the 64th are dropped.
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

    /// A signed LEB128 number; bits past the 64th are dropped.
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

    /// A string ended by a zero byte, which is read too.
    mutating func string() throws(Dwarfstd.DWARF.Error) -> String {
        let slice = bytes[position..<end]
        guard let zero = slice.firstIndex(of: 0) else { throw .truncated }
        defer { position = zero + 1 }
        return String(decoding: slice[..<zero], as: UTF8.self)
    }

    /// A count that is about to drive a loop, refused when the bytes left cannot hold that many entries of at least
    /// one byte each.
    mutating func count() throws(Dwarfstd.DWARF.Error) -> Int {
        let count = try unsigned()
        guard count <= UInt64(remaining) else { throw .truncated }
        return Int(count)
    }

    /// The string at `offset` in a string section such as `.debug_line_str`.
    static func string(in table: [UInt8], at offset: UInt64) throws(Dwarfstd.DWARF.Error) -> String {
        guard offset < UInt64(table.count) else { throw .truncated }
        var reader = Dwarfstd.DWARF.Reader(table, at: Int(offset))
        return try reader.string()
    }
}
