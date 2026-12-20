# Tooling and build hygiene

## Compiler warnings

```sh
# GCC / Clang
g++ -std=c++20 -Wall -Wextra -Wpedantic -Wconversion -Wshadow -Wnon-virtual-dtor -Werror ...
# MSVC (Visual Studio)
cl /W4 /WX /std:c++20 /analyze ...
# MinGW (GCC on Windows)
x86_64-w64-mingw32-g++ -Wall -Wextra -Wpedantic -std=c++20 -Werror ...
```

Treat warnings as errors in CI for changed targets, not necessarily for all legacy code at once.

## Sanitizers

Compile **and link** the test executable with the sanitizer. Run the reproducer, not just the build. Keep outputs distinct; use a separate uninstrumented debug build for Valgrind.

```sh
# Clang on a supported Linux target; do not combine TSan with ASan.
clang++ -std=c++20 -pthread -O1 -g -fno-omit-frame-pointer -fsanitize=address,undefined foo.cpp -o check-memory
clang++ -std=c++20 -pthread -O1 -g -fsanitize=thread foo.cpp -o check-races
# MSVC developer prompt (x86/x64)
cl /std:c++20 /EHsc /fsanitize=address /Zi foo.cpp /link /INCREMENTAL:NO
```

Check the target runtime, not just whether the driver accepts a flag. For MinGW, compile, link and launch a minimal program with the selected toolchain before recommending a sanitizer. A missing runtime is a toolchain gap, not a clean test.

[ASan](https://clang.llvm.org/docs/AddressSanitizer.html) · [UBSan](https://clang.llvm.org/docs/UndefinedBehaviorSanitizer.html) · [TSan](https://clang.llvm.org/docs/ThreadSanitizer.html) · [MSVC ASan](https://learn.microsoft.com/en-us/cpp/sanitizers/asan)

## Static analysis

```sh
# Use the target’s real defines and include paths from build/compile_commands.json
clang-tidy -p build foo.cpp
# cppcheck
cppcheck --enable=all --std=c++20 src/
# MSVC built-in
cl /analyze foo.cpp
# Include-What-You-Use (IWYU)
iwyu foo.cpp 2>&1 | fix_include -- src/
```

Run static analysis on modified files first, then expand scope when fixing baseline debt.

## Binary inspection

### MinGW / binutils (Windows and Linux)

If a MinGW executable links but fails before `main`, compare its imported DLL names with the actual runtime paths. `where.exe libstdc++-6.dll` can reveal an unrelated toolchain earlier in `PATH`. Retest with the compiler’s runtime directory first in a process-local environment.

```sh
# Disassemble
objdump -d -M intel foo.exe
# List symbols
nm --demangle foo.exe
# Show section sizes
size foo.exe
objdump -h foo.exe
# Inspect PE imports
objdump -p foo.exe | grep -A20 'Import'
# String search
strings foo.exe | grep -i password
# Preserve the original and its debug data
strip --strip-debug -o foo.stripped.exe foo.exe
# Relocations in object file
objdump -r foo.o
```

### Visual Studio / MSVC (Windows)

```sh
# PE headers, exports, imports, disassembly, symbols
dumpbin /headers foo.exe
dumpbin /exports foo.dll
dumpbin /imports foo.exe
dumpbin /disasm    foo.exe
dumpbin /symbols   foo.obj
# Generate PDB for debuggable builds
cl /Zi /Fd:foo.pdb foo.cpp
# WinDbg quick session
windbg -c "g; k; q" foo.exe
# VS Test Explorer / CTest integration
ctest --test-dir build -C Debug -V
```

### Linux tools

```sh
# ELF inspection
readelf -h foo           # ELF header
readelf -S foo           # sections
readelf -s foo           # symbols
readelf -d foo           # dynamic dependencies
ldd    ./foo             # trusted binaries only; for static inspection use readelf -d above
# Debugging
gdb    foo
lldb   foo
# System call tracing
strace -e trace=memory,file ./foo
ltrace ./foo
# Memory errors
valgrind --tool=memcheck --leak-check=full --show-leak-kinds=all ./foo
# Heap profile
valgrind --tool=massif ./foo
ms_print massif.out.* | head -50
# Performance
perf stat ./foo
perf record -g ./foo && perf report
```

## CMake hygiene

Set [compile database export](https://cmake.org/cmake/help/latest/prop_tgt/EXPORT_COMPILE_COMMANDS.html) before creating targets, e.g. `cmake -S . -B build -G Ninja -DCMAKE_EXPORT_COMPILE_COMMANDS=ON`. [Only Makefile and Ninja generators implement it](https://cmake.org/cmake/help/latest/variable/CMAKE_EXPORT_COMPILE_COMMANDS.html). Reconfigure after changing toolchain flags.

```cmake
# After add_library(mylib ...); PUBLIC if consumers need C++20 for the headers.
target_compile_features(mylib PUBLIC cxx_std_20)
if(MSVC OR CMAKE_CXX_COMPILER_FRONTEND_VARIANT STREQUAL "MSVC")
  target_compile_options(mylib PRIVATE /W4)
elseif(CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
  target_compile_options(mylib PRIVATE -Wall -Wextra)
endif()
```

## Suggested CI quality gates

- Debug + warnings-as-errors build
- Sanitizer build (ASan/UBSan)
- Unit test run via CTest
- Optional static analysis job (`clang-tidy` / `cppcheck`)

## Compile-time assertions

```cpp
static_assert(sizeof(uint32_t) == 4, "unexpected uint32_t size");
static_assert(std::is_trivially_copyable_v<MyHeader>);
```
