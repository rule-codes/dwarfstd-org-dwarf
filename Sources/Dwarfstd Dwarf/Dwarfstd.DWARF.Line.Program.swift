extension Dwarfstd.DWARF.Line {
    /// One line number program of a `.debug_line` section: its header's tables and the rows it produces.
    public struct Program: Sendable, Hashable {
        public let version: UInt16
        /// The include directories. Before version 5, whose indices count from 1, entry 0 is empty: the
        /// compilation directory, which only the compilation unit names.
        public let directories: [String]
        /// The file names, indexed by a row's `file` in every version. Before version 5, whose file numbers count
        /// from 1, entry 0 is empty.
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
    /// Every line program of a `.debug_line` section, in order.
    ///
    /// - Parameters:
    ///   - section: the bytes of `.debug_line` (`__debug_line` in a Mach-O file).
    ///   - lineStrings: the bytes of `.debug_line_str`, which version 5 names with `DW_FORM_line_strp`.
    ///   - strings: the bytes of `.debug_str`, which version 5 names with `DW_FORM_strp`.
    public static func all(
        in section: [UInt8],
        lineStrings: [UInt8] = [],
        strings: [UInt8] = []
    ) throws(Dwarfstd.DWARF.Error) -> [Self] {
        var reader = Dwarfstd.DWARF.Reader(section)
        var programs: [Self] = []
        while reader.remaining > 0 {
            programs.append(try read(&reader, lineStrings: lineStrings, strings: strings))
        }
        return programs
    }

    /// Reads the program at the reader's position and leaves the reader after it.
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
        let defaultIsStatement = try reader.byte() != 0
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
                defaultIsStatement: defaultIsStatement,
                lineBase: lineBase,
                lineRange: lineRange,
                opcodeBase: opcodeBase,
                operands: operands
            )
        )
        try machine.run(&reader, files: &files)
        return Self(version: version, directories: directories, files: files, rows: machine.rows)
    }

    /// The include directories before version 5: strings up to an empty one.
    private static func legacyDirectories(_ reader: inout Dwarfstd.DWARF.Reader) throws(Dwarfstd.DWARF.Error) -> [String] {
        var directories: [String] = []
        while true {
            let directory = try reader.string()
            if directory.isEmpty { return directories }
            directories.append(directory)
        }
    }

    /// The file names before version 5: name, directory, time and length, up to an empty name.
    private static func legacyFiles(_ reader: inout Dwarfstd.DWARF.Reader) throws(Dwarfstd.DWARF.Error) -> [Dwarfstd.DWARF.Line.File] {
        var files: [Dwarfstd.DWARF.Line.File] = []
        while true {
            let name = try reader.string()
            if name.isEmpty { return files }
            let directory = try reader.unsigned()
            _ = try reader.unsigned()
            _ = try reader.unsigned()
            files.append(Dwarfstd.DWARF.Line.File(name: name, directory: directory))
        }
    }
}
