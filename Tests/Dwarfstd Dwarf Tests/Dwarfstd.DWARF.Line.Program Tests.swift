import Dwarfstd_Dwarf
import Testing

enum `Dwarfstd.DWARF.Line.Program Tests` {}

extension `Dwarfstd.DWARF.Line.Program Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
    }
}

extension `Dwarfstd.DWARF.Line.Program Tests` {
    static func le(_ value: UInt64, _ width: Int) -> [UInt8] {
        (0..<width).map { UInt8(truncatingIfNeeded: value >> (8 * $0)) }
    }

    static func cstring(_ text: String) -> [UInt8] { Array(text.utf8) + [0] }

    /// A unit: its length, version, the bytes up to the header length (`prefix`), the header length, then the
    /// header's own fields and the opcodes.
    static func unit(version: UInt16, prefix: [UInt8] = [], header: [UInt8], program: [UInt8]) -> [UInt8] {
        let body = le(UInt64(version), 2) + prefix + le(UInt64(header.count), 4) + header + program
        return le(UInt64(body.count), 4) + body
    }

    /// Minimum instruction length, (maximum operations,) default `is_stmt`, line base -5, line range 14, opcode
    /// base 13 and the operand counts of opcodes 1 to 12.
    static func fields(minimum: UInt8, version: UInt16) -> [UInt8] {
        [minimum] + (version >= 4 ? [1] : []) + [1, 0xFB, 14, 13, 0, 1, 1, 1, 1, 0, 0, 0, 1, 0, 0, 1]
    }

    /// Version 4: one directory, one file, two special opcodes, a column and a copy, then the end of the sequence.
    static var four: [UInt8] {
        let tables = cstring("src") + [0] + cstring("a.swift") + [1, 0, 0] + [0]
        let program: [UInt8] =
            [0, 9, 2] + le(0x1000, 8)
            + [19]
            + [3, 3, 32]
            + [5, 7, 1]
            + [2, 2]
            + [0, 1, 1]
        return unit(version: 4, header: fields(minimum: 4, version: 4) + tables, program: program)
    }

    /// The `.debug_line_str` of `five`.
    static let lineStrings: [UInt8] = cstring("/src") + cstring("lib")

    /// Version 5: directories by `DW_FORM_line_strp`, a file by `DW_FORM_string`, `DW_FORM_data1` and an MD5.
    static var five: [UInt8] {
        let directories: [UInt8] = [1, 1, 0x1F, 2] + le(0, 4) + le(5, 4)
        let files: [UInt8] = [3, 1, 0x08, 2, 0x0B, 5, 0x1E, 1] + cstring("b.swift") + [1] + [UInt8](repeating: 0, count: 16)
        let program: [UInt8] = [4, 0] + [0, 9, 2] + le(0x20, 8) + [1] + [2, 4] + [0, 1, 1]
        return unit(version: 5, prefix: [8, 0], header: fields(minimum: 1, version: 5) + directories + files, program: program)
    }
}

extension `Dwarfstd.DWARF.Line.Program Tests`.Test.Unit {
    @Test
    func `a version 4 program gives its tables and rows`() throws {
        let programs = try Dwarfstd.DWARF.Line.Program.all(in: `Dwarfstd.DWARF.Line.Program Tests`.four)
        let program = try #require(programs.first)
        #expect(programs.count == 1)
        #expect(program.version == 4)
        #expect(program.directories == ["", "src"])
        #expect(program.files == [.init(name: "", directory: 0), .init(name: "a.swift", directory: 1)])
        #expect(program.rows.map(\.address) == [0x1000, 0x1004, 0x1004, 0x100C])
        #expect(program.rows.map(\.line) == [2, 5, 5, 5])
        #expect(program.rows.map(\.column) == [0, 0, 7, 7])
        #expect(program.rows.map(\.file) == [1, 1, 1, 1])
        #expect(program.rows.map(\.isSequenceEnd) == [false, false, false, true])
        #expect(program.rows.map(\.isStatement) == [true, true, true, true])
    }

    @Test
    func `a version 5 program reads its tables through their forms`() throws {
        let programs = try Dwarfstd.DWARF.Line.Program.all(
            in: `Dwarfstd.DWARF.Line.Program Tests`.five,
            lineStrings: `Dwarfstd.DWARF.Line.Program Tests`.lineStrings
        )
        let program = try #require(programs.first)
        #expect(program.version == 5)
        #expect(program.directories == ["/src", "lib"])
        #expect(program.files == [.init(name: "b.swift", directory: 1)])
        #expect(program.rows.map(\.address) == [0x20, 0x24])
        #expect(program.rows.map(\.file) == [0, 0])
        #expect(program.rows.map(\.line) == [1, 1])
    }

    @Test
    func `the programs of a section are read one after another`() throws {
        let section = `Dwarfstd.DWARF.Line.Program Tests`.four + `Dwarfstd.DWARF.Line.Program Tests`.five
        let programs = try Dwarfstd.DWARF.Line.Program.all(in: section, lineStrings: `Dwarfstd.DWARF.Line.Program Tests`.lineStrings)
        #expect(programs.map(\.version) == [4, 5])
    }
}

extension `Dwarfstd.DWARF.Line.Program Tests`.Test.`Edge Case` {
    @Test
    func `a program cut short is refused`() {
        #expect(throws: Dwarfstd.DWARF.Error.truncated) {
            try Dwarfstd.DWARF.Line.Program.all(in: Array(`Dwarfstd.DWARF.Line.Program Tests`.four.dropLast()))
        }
    }

    @Test
    func `an unknown version is refused`() {
        var bytes = `Dwarfstd.DWARF.Line.Program Tests`.four
        bytes[4] = 6
        #expect(throws: Dwarfstd.DWARF.Error.version(6)) { try Dwarfstd.DWARF.Line.Program.all(in: bytes) }
    }

    @Test
    func `a line range of zero is refused`() {
        var bytes = `Dwarfstd.DWARF.Line.Program Tests`.four
        bytes[14] = 0
        #expect(throws: Dwarfstd.DWARF.Error.range) { try Dwarfstd.DWARF.Line.Program.all(in: bytes) }
    }

    @Test
    func `a string offset past the string section is refused`() {
        #expect(throws: Dwarfstd.DWARF.Error.truncated) {
            try Dwarfstd.DWARF.Line.Program.all(in: `Dwarfstd.DWARF.Line.Program Tests`.five, lineStrings: [0])
        }
    }

    @Test
    func `a file count past the header is refused, not allocated`() {
        var bytes = `Dwarfstd.DWARF.Line.Program Tests`.five
        let count = 4 + 2 + 2 + 4 + 18 + 4 + 8 + 7
        bytes.replaceSubrange(count..<(count + 1), with: [0xFF, 0xFF, 0xFF, 0xFF, 0x0F])
        bytes.replaceSubrange(0..<4, with: `Dwarfstd.DWARF.Line.Program Tests`.le(UInt64(bytes.count - 4), 4))
        #expect(throws: Dwarfstd.DWARF.Error.truncated) {
            try Dwarfstd.DWARF.Line.Program.all(in: bytes, lineStrings: `Dwarfstd.DWARF.Line.Program Tests`.lineStrings)
        }
    }
}
