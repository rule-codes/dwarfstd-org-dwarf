public import Dwarfstd_Dwarf

extension Dwarfstd.DWARF.Line.Program {
    @frozen
    public enum Laws {}
}

extension Dwarfstd.DWARF.Line.Program.Laws {
    public static func versions(of section: [UInt8], lineStrings: [UInt8] = [], strings: [UInt8] = []) -> Bool {
        do throws(Dwarfstd.DWARF.Error) {
            let programs = try Dwarfstd.DWARF.Line.Program.all(in: section, lineStrings: lineStrings, strings: strings)
            return programs.allSatisfy { (2...5).contains($0.version) }
        } catch .version(let version) {
            return !(2...5).contains(version)
        } catch .length(let length) {
            return (0xFFFF_FFF0...0xFFFF_FFFE).contains(length)
        } catch {
            return true
        }
    }

    public static func legacy(of section: [UInt8], lineStrings: [UInt8] = [], strings: [UInt8] = []) -> Bool {
        guard case .success(let programs) = read(section, lineStrings: lineStrings, strings: strings) else { return true }
        return programs.filter { $0.version < 5 }.allSatisfy { program in
            program.directories.first?.isEmpty == true && program.files.first == Dwarfstd.DWARF.Line.File(name: "", directory: 0)
        }
    }

    public static func bounded(_ section: [UInt8], lineStrings: [UInt8] = [], strings: [UInt8] = []) -> Bool {
        guard case .success(let programs) = read(section, lineStrings: lineStrings, strings: strings) else { return true }
        return programs.reduce(0) { $0 + $1.rows.count + $1.files.count } <= section.count
    }

    public static func truncation(of unit: [UInt8], lineStrings: [UInt8] = [], strings: [UInt8] = []) -> Bool {
        guard case .success(let programs) = read(unit, lineStrings: lineStrings, strings: strings), programs.count == 1
        else { return true }
        return (1..<unit.count).allSatisfy { count in
            do throws(Dwarfstd.DWARF.Error) {
                _ = try Dwarfstd.DWARF.Line.Program.all(in: Array(unit.prefix(count)), lineStrings: lineStrings, strings: strings)
                return false
            } catch {
                return error == .truncated
            }
        }
    }

    public static func concatenation(
        _ first: [UInt8],
        _ second: [UInt8],
        lineStrings: [UInt8] = [],
        strings: [UInt8] = []
    ) -> Bool {
        guard
            case .success(let head) = read(first, lineStrings: lineStrings, strings: strings),
            case .success(let tail) = read(second, lineStrings: lineStrings, strings: strings)
        else { return true }
        return read(first + second, lineStrings: lineStrings, strings: strings) == .success(head + tail)
    }

    public static func special(opcode: UInt8, minimum: UInt8, lineBase: Int8, lineRange: UInt8, opcodeBase: UInt8) -> Bool {
        guard lineRange > 0, opcodeBase > 0, opcode >= opcodeBase else { return true }
        let adjusted = opcode - opcodeBase
        let expected = Dwarfstd.DWARF.Line.Row(
            address: UInt64(adjusted / lineRange) &* UInt64(minimum),
            file: 1,
            line: 1 &+ UInt64(bitPattern: Int64(lineBase) + Int64(adjusted % lineRange)),
            column: 0,
            isSequenceEnd: false
        )
        let header = Self.header(minimum: minimum, lineBase: lineBase, lineRange: lineRange, opcodeBase: opcodeBase)
        return rows(Self.unit(header: header, program: [opcode])) == [expected]
    }

    public static func skipped(opcode: UInt8, operands: [UInt64]) -> Bool {
        guard opcode > 12, opcode < 255, operands.count <= 255 else { return true }
        var counts = [UInt8](repeating: 0, count: Int(opcode))
        counts[Int(opcode) - 1] = UInt8(operands.count)
        let header = Self.header(minimum: 1, lineBase: -5, lineRange: 14, opcodeBase: opcode + 1, counts: counts)
        let program = [opcode] + operands.flatMap(Self.leb128) + [1]
        let expected = Dwarfstd.DWARF.Line.Row(address: 0, file: 1, line: 1, column: 0, isSequenceEnd: false)
        return rows(Self.unit(header: header, program: program)) == [expected]
    }

    public static func sequence(address: UInt64, advance: Int32) -> Bool {
        let header = Self.header(minimum: 1, lineBase: -5, lineRange: 14, opcodeBase: 13)
        let program = [0, 9, 2] + Self.little(address, 8) + [3] + Self.leb128(signed: Int64(advance)) + [0, 1, 1] + [1]
        let rows = rows(Self.unit(header: header, program: program))
        return rows == [
            Dwarfstd.DWARF.Line.Row(address: address, file: 1, line: 1 &+ UInt64(bitPattern: Int64(advance)), column: 0, isSequenceEnd: true),
            Dwarfstd.DWARF.Line.Row(address: 0, file: 1, line: 1, column: 0, isSequenceEnd: false),
        ]
    }
}

extension Dwarfstd.DWARF.Line.Program.Laws {
    private static let standard: [UInt8] = [0, 1, 1, 1, 1, 0, 0, 0, 1, 0, 0, 1]

    private static func read(
        _ section: [UInt8],
        lineStrings: [UInt8],
        strings: [UInt8]
    ) -> Result<[Dwarfstd.DWARF.Line.Program], Dwarfstd.DWARF.Error> {
        do throws(Dwarfstd.DWARF.Error) {
            return .success(try Dwarfstd.DWARF.Line.Program.all(in: section, lineStrings: lineStrings, strings: strings))
        } catch {
            return .failure(error)
        }
    }

    private static func rows(_ unit: [UInt8]) -> [Dwarfstd.DWARF.Line.Row]? {
        guard case .success(let programs) = read(unit, lineStrings: [], strings: []) else { return nil }
        return programs.first?.rows
    }

    private static func header(
        minimum: UInt8,
        lineBase: Int8,
        lineRange: UInt8,
        opcodeBase: UInt8,
        counts: [UInt8]? = nil
    ) -> [UInt8] {
        let counts = counts ?? (0..<max(0, Int(opcodeBase) - 1)).map { $0 < standard.count ? standard[$0] : 0 }
        return [minimum, 1, 1, UInt8(bitPattern: lineBase), lineRange, opcodeBase] + counts + [0, 0]
    }

    private static func unit(header: [UInt8], program: [UInt8]) -> [UInt8] {
        let body = little(4, 2) + little(UInt64(header.count), 4) + header + program
        return little(UInt64(body.count), 4) + body
    }

    private static func little(_ value: UInt64, _ width: Int) -> [UInt8] {
        (0..<width).map { UInt8(truncatingIfNeeded: value >> (8 * $0)) }
    }

    private static func leb128(_ value: UInt64) -> [UInt8] {
        var value = value
        var bytes: [UInt8] = []
        repeat {
            let low = UInt8(value & 0x7F)
            value >>= 7
            bytes.append(value == 0 ? low : low | 0x80)
        } while value != 0
        return bytes
    }

    private static func leb128(signed value: Int64) -> [UInt8] {
        var value = value
        var bytes: [UInt8] = []
        while true {
            let low = UInt8(truncatingIfNeeded: value) & 0x7F
            value >>= 7
            if (value == 0 && low & 0x40 == 0) || (value == -1 && low & 0x40 != 0) {
                bytes.append(low)
                return bytes
            }
            bytes.append(low | 0x80)
        }
    }
}
