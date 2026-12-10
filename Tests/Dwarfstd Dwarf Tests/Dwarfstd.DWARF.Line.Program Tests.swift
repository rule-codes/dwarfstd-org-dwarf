import Dwarfstd_Dwarf
import Dwarfstd_Dwarf_Test_Support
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
    static func unit(version: UInt16, prefix: [UInt8] = [], header: [UInt8], program: [UInt8]) -> [UInt8] {
        let body = le(UInt64(version), 2) + prefix + le(UInt64(header.count), 4) + header + program
        return le(UInt64(body.count), 4) + body
    }
    static func fields(minimum: UInt8, version: UInt16) -> [UInt8] {
        [minimum] + (version >= 4 ? [1] : []) + [1, 0xFB, 14, 13, 0, 1, 1, 1, 1, 0, 0, 0, 1, 0, 0, 1]
    }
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
    static let lineStrings: [UInt8] = cstring("/src") + cstring("lib")
    static func five(directories: [UInt8], files: [UInt8]) -> [UInt8] {
        let program: [UInt8] = [0, 9, 2] + le(0x20, 8) + [1] + [0, 1, 1]
        return unit(version: 5, prefix: [8, 0], header: fields(minimum: 1, version: 5) + directories + files, program: program)
    }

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

extension `Dwarfstd.DWARF.Line.Program Tests`.Test.Unit {
    @Test
    func `a version 5 header may hold empty tables`() throws {
        let programs = try Dwarfstd.DWARF.Line.Program.all(in: `Dwarfstd.DWARF.Line.Program Tests`.five(directories: [0, 0], files: [0, 0]))
        let program = try #require(programs.first)
        #expect(program.directories.isEmpty)
        #expect(program.files.isEmpty)
        #expect(program.rows.map(\.address) == [0x20, 0x20])
    }
}

extension `Dwarfstd.DWARF.Line.Program Tests`.Test.Unit {
    static var sections: [(section: [UInt8], lineStrings: [UInt8])] {
        let four = `Dwarfstd.DWARF.Line.Program Tests`.four
        let five = `Dwarfstd.DWARF.Line.Program Tests`.five
        let strings = `Dwarfstd.DWARF.Line.Program Tests`.lineStrings
        var version = four
        version[4] = 6
        var reserved = four
        reserved.replaceSubrange(0..<4, with: [0xF0, 0xFF, 0xFF, 0xFF])
        return [(four, []), (five, strings), (four + five, strings), (version, []), (reserved, []), (five, [0]), ([], [])]
    }

    @Test
    func `every version read is 2 to 5, and every refusal names why`() {
        for (section, lineStrings) in Self.sections {
            let holds = Dwarfstd.DWARF.Line.Program.Laws.versions(of: section, lineStrings: lineStrings)
            #expect(holds)
        }
    }

    @Test
    func `before version 5 entry 0 of directories and files is empty`() {
        for (section, lineStrings) in Self.sections {
            let holds = Dwarfstd.DWARF.Line.Program.Laws.legacy(of: section, lineStrings: lineStrings)
            #expect(holds)
        }
    }

    @Test
    func `no section gives more rows and files than it has bytes`() {
        for (section, lineStrings) in Self.sections {
            let holds = Dwarfstd.DWARF.Line.Program.Laws.bounded(section, lineStrings: lineStrings)
            #expect(holds)
        }
    }

    @Test
    func `every prefix of a unit is refused as truncated`() {
        let four = Dwarfstd.DWARF.Line.Program.Laws.truncation(of: `Dwarfstd.DWARF.Line.Program Tests`.four)
        let five = Dwarfstd.DWARF.Line.Program.Laws.truncation(
            of: `Dwarfstd.DWARF.Line.Program Tests`.five,
            lineStrings: `Dwarfstd.DWARF.Line.Program Tests`.lineStrings
        )
        #expect(four)
        #expect(five)
    }

    @Test
    func `a section reads as its units one after another`() {
        let holds = Dwarfstd.DWARF.Line.Program.Laws.concatenation(
            `Dwarfstd.DWARF.Line.Program Tests`.four,
            `Dwarfstd.DWARF.Line.Program Tests`.five,
            lineStrings: `Dwarfstd.DWARF.Line.Program Tests`.lineStrings
        )
        #expect(holds)
    }

    @Test(arguments: [UInt8(1), 4], [Int8(-5), -1, 0, 3])
    func `a special opcode advances address and line as section 6.2.5.1 says`(minimum: UInt8, lineBase: Int8) {
        for lineRange in [UInt8(1), 4, 14] {
            for opcodeBase in [UInt8(1), 10, 13] {
                let holds = (opcodeBase...255).allSatisfy { opcode in
                    Dwarfstd.DWARF.Line.Program.Laws.special(
                        opcode: opcode,
                        minimum: minimum,
                        lineBase: lineBase,
                        lineRange: lineRange,
                        opcodeBase: opcodeBase
                    )
                }
                #expect(holds)
            }
        }
    }

    @Test(arguments: [UInt8(13), 20, 254], [[], [0], [1, 300], [UInt64.max, 0, 127]] as [[UInt64]])
    func `an unknown standard opcode is skipped by its operand count`(opcode: UInt8, operands: [UInt64]) {
        let holds = Dwarfstd.DWARF.Line.Program.Laws.skipped(opcode: opcode, operands: operands)
        #expect(holds)
    }

    @Test(arguments: [UInt64(0), 0x1000, .max], [Int32(0), 1, -1, 63, 64, -65, .max, .min])
    func `an end of sequence appends its row and resets the registers`(address: UInt64, advance: Int32) {
        let holds = Dwarfstd.DWARF.Line.Program.Laws.sequence(address: address, advance: advance)
        #expect(holds)
    }
}

extension `Dwarfstd.DWARF.Line.Program Tests`.Test.`Edge Case` {
    @Test
    func `entries without an entry format are refused`() {
        #expect(throws: Dwarfstd.DWARF.Error.truncated) {
            try Dwarfstd.DWARF.Line.Program.all(in: `Dwarfstd.DWARF.Line.Program Tests`.five(directories: [0, 1], files: [0, 0]))
        }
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
