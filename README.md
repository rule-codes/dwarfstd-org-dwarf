# dwarfstd-org-dwarf

The DWARF line number program, versions 2 to 5, read from its bytes in plain Swift.

Class: standard.

## Products

- `Dwarfstd Dwarf` (library)
- `Dwarfstd Dwarf Test Support` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Dwarfstd_Dwarf

- `Dwarfstd` (enum)
- `Dwarfstd.DWARF` (enum)
- `Dwarfstd.DWARF.Error` (enum)
- `Dwarfstd.DWARF.Line` (enum)
- `Dwarfstd.DWARF.Line.File` (struct)
- `Dwarfstd.DWARF.Line.Program` (struct)
- `Dwarfstd.DWARF.Line.Row` (struct)

## Laws

- `Dwarfstd.DWARF.Line.Program.Laws.bounded(_:lineStrings:strings:)`
- `Dwarfstd.DWARF.Line.Program.Laws.concatenation(_:_:lineStrings:strings:)`
- `Dwarfstd.DWARF.Line.Program.Laws.legacy(of:lineStrings:strings:)`
- `Dwarfstd.DWARF.Line.Program.Laws.sequence(address:advance:)`
- `Dwarfstd.DWARF.Line.Program.Laws.skipped(opcode:operands:)`
- `Dwarfstd.DWARF.Line.Program.Laws.special(opcode:minimum:lineBase:lineRange:opcodeBase:)`
- `Dwarfstd.DWARF.Line.Program.Laws.truncation(of:lineStrings:strings:)`
- `Dwarfstd.DWARF.Line.Program.Laws.versions(of:lineStrings:strings:)`
