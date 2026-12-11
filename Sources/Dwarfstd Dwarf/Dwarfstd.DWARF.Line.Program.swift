extension Dwarfstd.DWARF.Line {
    @frozen public struct Program: Hashable {
        public let version: UInt16
        public let directories: [String]
        public let files: [File]
        public let rows: [Row]

        public init(version: UInt16, directories: [String], files: [File], rows: [Row]) {
            self.version = version
            self.directories = directories
            self.files = files
            self.rows = rows
        }
    }
}

extension Dwarfstd.DWARF.Line.Program {
    public static func all(
        in section: [UInt8],
        lineStrings: [UInt8] = [],
        strings: [UInt8] = []
    ) throws(Dwarfstd.DWARF.Error) -> [Self] {
        var reader = Dwarfstd.DWARF.Reader(section)
        var programs: [Self] = []
        programs.reserveCapacity(units(in: reader))
        while reader.remaining > 0 {
            programs.append(try read(&reader, lineStrings: lineStrings, strings: strings))
        }
        return programs
    }

    private static func read(
        _ outer: inout Dwarfstd.DWARF.Reader,
        lineStrings: [UInt8],
        strings: [UInt8]
    ) throws(Dwarfstd.DWARF.Error) -> Self {
        var offsetSize = 4
        var length = try outer.integer(width: 4)
        if length == 0xFFFF_FFFF {
            offsetSize = 8
            length = try outer.integer(width: 8)
        } else if length >= 0xFFFF_FFF0 {
            throw .length(UInt32(length))
        }
        guard length <= UInt64(outer.remaining) else { throw .truncated }
        var reader = outer
        reader.end = outer.position + Int(length)
        outer.position = reader.end

        let version = UInt16(try reader.integer(width: 2))
        guard (2...5).contains(version) else { throw .version(version) }
        if version >= 5 { try reader.skip(2) }
        let headerLength = try reader.integer(width: offsetSize)
        guard headerLength <= UInt64(reader.remaining) else { throw .truncated }
        let start = reader.position + Int(headerLength)
        let minimumInstructionLength = try reader.byte()
        if version >= 4 { try reader.skip(1) }
        try reader.skip(1)
        let lineBase = Int8(bitPattern: try reader.byte())
        let lineRange = try reader.byte()
        guard lineRange != 0 else { throw .range }
        let opcodeBase = try reader.byte()
        let count = max(0, Int(opcodeBase) - 1)
        guard count <= reader.remaining else { throw .truncated }
        let operands = Array(reader.bytes[reader.position..<(reader.position + count)])
        reader.position += count

        let directories: [String]
        var files: [Dwarfstd.DWARF.Line.File]
        if version >= 5 {
            let table = Dwarfstd.DWARF.Line.Table(offsetSize: offsetSize, lineStrings: lineStrings, strings: strings)
            directories = try table.entries(&reader).map(\.name)
            files = try table.entries(&reader)
        } else {
            directories = [""] + (try legacyDirectories(&reader))
            files = [Dwarfstd.DWARF.Line.File(name: "", directory: 0)] + (try legacyFiles(&reader))
        }

        reader.position = start
        var machine = Dwarfstd.DWARF.Line.Machine(
            Dwarfstd.DWARF.Line.Header(
                version: version,
                minimumInstructionLength: minimumInstructionLength,
                lineBase: lineBase,
                lineRange: lineRange,
                opcodeBase: opcodeBase,
                operands: operands
            )
        )
        try machine.run(&reader, files: &files)
        return Self(version: version, directories: directories, files: files, rows: machine.rows)
    }

    private static func units(in reader: Dwarfstd.DWARF.Reader) -> Int {
        var reader = reader
        var count = 0
        do throws(Dwarfstd.DWARF.Error) {
            while reader.remaining > 0 {
                var length = try reader.integer(width: 4)
                if length == 0xFFFF_FFFF { length = try reader.integer(width: 8) }
                guard length <= UInt64(reader.remaining) else { return count }
                reader.position += Int(length)
                count += 1
            }
        } catch {}
        return count
    }

    private static func legacyDirectories(_ reader: inout Dwarfstd.DWARF.Reader) throws(Dwarfstd.DWARF.Error) -> [String] {
        var directories: [String] = []
        directories.reserveCapacity(legacyEntries(in: reader, operands: 0))
        while true {
            let directory = try reader.string()
            if directory.isEmpty { return directories }
            directories.append(directory)
        }
    }

    private static func legacyFiles(_ reader: inout Dwarfstd.DWARF.Reader) throws(Dwarfstd.DWARF.Error) -> [Dwarfstd.DWARF.Line.File] {
        var files: [Dwarfstd.DWARF.Line.File] = []
        files.reserveCapacity(legacyEntries(in: reader, operands: 3))
        while true {
            let name = try reader.string()
            if name.isEmpty { return files }
            let directory = try reader.unsigned()
            _ = try reader.unsigned()
            _ = try reader.unsigned()
            files.append(Dwarfstd.DWARF.Line.File(name: name, directory: directory))
        }
    }

    private static func legacyEntries(in reader: Dwarfstd.DWARF.Reader, operands: Int) -> Int {
        var reader = reader
        var count = 0
        do throws(Dwarfstd.DWARF.Error) {
            while let length = reader.stringLength(), length > 0 {
                reader.position += length + 1
                for _ in 0..<operands { _ = try reader.unsigned() }
                count += 1
            }
        } catch {}
        return count
    }
}
