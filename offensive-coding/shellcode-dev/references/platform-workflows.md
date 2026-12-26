# Platform Workflows

## 1) Windows x64 workflow (PIC + syscall-oriented)

1. Define contract
   - entry register assumptions
   - max size + bad-byte set
   - API path: Win32 vs Nt* direct/indirect
2. Build minimal PIC core
   - resolve modules/APIs without static IAT dependency where needed
   - preserve non-volatiles and shadow-space compliance
3. Add memory lifecycle
   - allocate -> copy/decode -> set execute permissions -> transfer control
   - verify cleanup path for failed transitions
4. Validate
   - disassemble bytes and inspect prologue/epilogue
   - debug with WinDbg/x64dbg for stack/register correctness
   - verify call stack/source address expectations if using indirect syscall gate

### Carrier build (CMake)

Link the payload as a NASM static library instead of pasting a hand-converted byte array; the payload architecture then matches the loader by construction.

```cmake
enable_language(ASM_NASM)                     # before any target that uses it; -f win64 / -f win32 is selected on Windows
add_library(payload_nasm STATIC payload.asm)  # payload bytes sit between two extern labels
add_executable(loader WIN32 loader.c)         # WIN32 = GUI-subsystem host (WinMain entry), no console
target_link_libraries(loader payload_nasm)    # read the blob through the extern labels; the reference keeps it in the link
```

Re-encrypt the strings per build with a script that draws a fresh key and emits a NASM include: `add_custom_command(OUTPUT <include> COMMAND ...)`, then make `payload.asm` depend on it (`set_source_files_properties(payload.asm PROPERTIES OBJECT_DEPENDS <include>)`). Not `PRE_BUILD`: it runs before the target's other rules only on Visual Studio generators and behaves as `PRE_LINK` (after compilation) on every other generator, so the include does not exist when NASM assembles. A `TARGET`-bound custom command runs only when the target itself is rebuilt, so an up-to-date target keeps its old blob.

### C to shellcode (MinGW)

Write the payload in C with no globals and no library calls (helpers `static`), then extract `.text`:

```bash
x86_64-w64-mingw32-gcc -c -Os -ffreestanding -fno-stack-protector -fno-asynchronous-unwind-tables -o payload.o payload.c
objcopy -O binary --only-section=.text payload.o payload.bin
objdump -r payload.o        # criterion: zero relocations in [.text]
```

Any relocation in `.text` breaks the blob: on the unlinked ELF `.o` `objcopy` leaves a non-static call as `e8 00 00 00 00` and a global or string as `R_X86_64_PC32` into `.data`/`.rodata`; MinGW shows `IMAGE_REL_AMD64_REL32` into `.data`/`.rdata`; Ubuntu's default `-fstack-protector-strong` adds a `__stack_chk_fail` call. Move data into the code section with inline assembly or compute it at runtime; `-fno-asynchronous-unwind-tables` drops `.eh_frame` from the linked image, not `.text`. One payload from a MinGW C build ran on Windows 10.

### Windows pitfalls checklist

- Missing shadow space before indirect calls
- Broken `rcx/r10` handoff in syscall stubs
- Hardcoded SSN values across OS builds
- Assuming one ntdll gadget is always clean
- PE export/relocation parser mistakes in reflective path

---

## 2) Linux x64 workflow (syscall + mmap/mprotect)

1. Build bootstrap payload with explicit syscall ABI assumptions
2. Request memory with `mmap` and check failures explicitly
3. Stage/decode payload (if staged), then `mprotect` to RX/RWX as needed
4. Transfer control and keep deterministic return/error behavior
5. Validate with debugger + syscall trace and replay with fixed payload bytes

### Linux pitfalls checklist

- Incorrect `rax/r10` argument placement for syscalls
- Using wrong alignment/page math for `mprotect`
- Assuming vDSO fixed address
- Ignoring short reads in staged receive loops

---

## 3) Linux aarch64 workflow

1. Confirm arm64 ABI and stack alignment constraints
2. Use `x8` syscall numbers and `x0-x5` args consistently
3. Keep decoder/stager branch-safe (no accidental clobber of link register semantics)
4. Emulate first, then runtime-debug on arm64 target

### aarch64 pitfalls checklist

- Stack misalignment at function boundaries
- Carrying x64 register habits into arm64 codegen
- Decoder loops that break due to width/sign mistakes
- Stale I-cache after writing a stage: D- and I-caches are not coherent, so before branching into code the loader has just written, for each cache line `dc cvau` → `dsb ish` → `ic ivau` → `dsb ish` → `isb`; take the line size from `CTR_EL0` (D: `4 << ((ctr >> 16) & 0xf)`, I: `4 << (ctr & 0xf)`), never a hardcoded stride ([Arm: Caches and Self-Modifying Code](https://developer.arm.com/community/arm-community-blogs/b/architectures-and-processors-blog/posts/caches-self-modifying-code-implementing-clear-cache))

---

## 4) macOS x64/arm64 workflow

1. Treat syscall behavior as XNU-specific, not Linux-compatible
2. Validate syscall identifiers against current XNU syscall tables
3. For in-memory loaders, build the `MH_DYLIB` image against dyld's checks ([dyld-1122.1 MachOAnalyzer.cpp](https://github.com/apple-oss-distributions/dyld/blob/dyld-1122.1/common/MachOAnalyzer.cpp), [MachOLayout.cpp](https://github.com/apple-oss-distributions/dyld/blob/dyld-1122.1/common/MachOLayout.cpp)):
   - header `MH_MAGIC_64` (`0xfeedfacf`; byte-swapped `0xcffaedfe`), filetype `MH_DYLIB` (0x6), flags `MH_NOUNDEFS | MH_DYLDLINK | MH_PIE` (0x1 | 0x4 | 0x200000)
   - `__TEXT` segment at file offset 0 spanning header plus load commands; `__LINKEDIT` last, with at least one non-empty blob (`strsize >= 1`, exports trie or function-starts) — dyld4 rejects an all-empty LINKEDIT ("missing LINKEDIT")
   - `LC_ID_DYLIB` (dyld4 requires it for every `MH_DYLIB`), `LC_SYMTAB`, `LC_DYSYMTAB`, plus one of `LC_DYLD_INFO`/`LC_DYLD_INFO_ONLY` or `LC_DYLD_CHAINED_FIXUPS` — neither dyld2 nor dyld4 requires `LC_DYLD_INFO_ONLY` by itself
   - an `LC_BUILD_VERSION` SDK >= macOS 13.0 also enforces at least one `LC_LOAD_DYLIB` (libSystem); SDK >= macOS 14.0 also `LC_UUID`
   - arm64: the kernel checks each segment's *file offset* against the 16 KiB page (`LOAD_BADMACHO` -> `EBADMACHO`), not vmaddr ([xnu mach_loader.c](https://github.com/apple-oss-distributions/xnu/blob/f6217f891ac0bb64f3d375211650a4c1ff8ca1ea/bsd/kern/mach_loader.c)); a loader that maps the segments itself never passes through that check
   - validate `0xfeedfacf`/`0xcffaedfe` right after any in-memory decrypt, before parsing
4. Debug on the exact major/minor target environment when possible

### macOS pitfalls checklist

- Reusing Linux syscall assumptions
- `dlopen` of the unversioned `/usr/lib/libcrypto.dylib` or `libssl.dylib` from a third-party binary aborts since macOS 10.15 ("Invalid dylib load. Clients should not load the unversioned libcrypto dylib"): use Security.framework or CommonCrypto
- `SecTransform` is unsupported since macOS 13.0 (`SecDecodeTransformCreate` included): decode PEM or base64 by hand; wrap keys with `SecKeyCreateEncryptedData()` (macOS 10.12 or later)
- arm64 alignment/calling errors masked in synthetic tests

---

## 5) Cross-platform release gate

A payload variant is release-ready only if:

- ABI invariants pass on target architecture
- memory transition paths (`alloc -> write/decode -> exec`) are deterministic
- staged path tolerates partial transport behavior
- static + emulation + runtime tests all pass with same byte blob

## 2025-2026 kernel deltas that break assumptions

- **`mseal()` (Linux 6.10+)**: irreversible sealing of a mapping against `mprotect`/`munmap`/`mremap`. A sealed region can never be flipped to RWX — seal your own exec mappings only *after* the final RX transition, and expect hardened hosts to seal system mappings. No glibc wrapper; direct syscall ([kernel docs](https://docs.kernel.org/userspace-api/mseal.html), [Trail of Bits deep dive](https://blog.trailofbits.com/2024/10/25/a-deep-dive-into-linuxs-new-mseal-syscall)).
- **System-mapping protection**: [Linux 6.15 documentation](https://docs.kernel.org/6.15/userspace-api/mseal.html) describes `CONFIG_MSEAL_SYSTEM_MAPPINGS` for supported architectures. Record the actual kernel configuration; the version alone does not establish whether system mappings are sealed.
- **arm64 BTI/PAC userspace**: on BTI-marked images the kernel sets the guarded-page bit — indirect branches in shellcode landing outside `bti` landing pads fault ([Arm PAC/BTI enablement](https://developer.arm.com/community/arm-community-blogs/b/architectures-and-processors-blog/posts/enabling-pac-and-bti-on-aarch64)). Check `HWCAP_PAC`/`HWCAP_BTI` before assuming free indirect dispatch on aarch64.
