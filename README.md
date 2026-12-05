# dwarfstd-org-dwarf

Use this package when you need to know which source line a machine instruction came from, and import the `DWARF` product, whose types live under `DWARF`, the debugging format published at dwarfstd.org. `DWARF.Line.Program.all(in: section)` reads every line number program of a `.debug_line` section and runs its opcodes: each program gives its include `directories`, its `files` and its `rows`, each row an address with its file, line and column. Version 5 names its strings in other sections, so pass the bytes of `.debug_line_str` as `lineStrings` and of `.debug_str` as `strings`. The reader is plain Swift over arrays of bytes and builds on Linux too; to find the sections in an object file, read it with a reader of its format, such as apple-mach-o.

## Laws

- Versions 2 to 5 are read, in the 32-bit and the 64-bit DWARF format. Any other version is refused with `DWARF.Error.version(_:)`, and a unit length in the reserved range with `DWARF.Error.length(_:)`.
- A row is appended by a special opcode, `DW_LNS_copy` and `DW_LNE_end_sequence`, exactly as section 6.2.5 of the specification says; the last row of a sequence has `isSequenceEnd`. Opcodes are run as the header describes them: a standard opcode this reader does not know is skipped by its operand count.
- `files` is indexed by a row's `file` in every version. Version 5 counts from 0. Before version 5, files and directories count from 1, so entry 0 of each is empty; `DW_LNE_define_file` adds to `files`.
- In a version 5 header, `DW_LNCT_path` and `DW_LNCT_directory_index` are read in the forms `DW_FORM_string`, `DW_FORM_line_strp`, `DW_FORM_strp`, `DW_FORM_udata`, `DW_FORM_sdata` and `DW_FORM_data1` to `DW_FORM_data8`; other content, such as an MD5, is read past, in the block and `DW_FORM_data16` forms too. A form that needs `.debug_str_offsets`, or one a header may not use, is refused with `DWARF.Error.form(_:)`.
- Addresses are the ones the program sets. No relocation is applied, so in a relocatable object they are offsets before relocation.
- A structure that runs past its unit or its section, a string offset past its string section, or a count larger than the bytes left could hold, is refused with `DWARF.Error.truncated`; a `line_range` of 0 with `DWARF.Error.range`. No input traps, and no count allocates more than its bytes could hold.
