# Flaky tests and debugging

## Anti-flake rules

- No sleeps for synchronization; use latches/condition variables.
- No shared global mutable state across tests.
- Unique temp directories per test.
- Deterministic random seeds (seed via env variable).
- Avoid time-dependent assertions; use relative durations.

## Debugging workflow

1. Repeat the registered test with `ctest --test-dir build -R '^TestName$' --repeat until-fail:50 --no-tests=error --output-on-failure`. Count actual runs. `until-pass` instead accepts a later success and can hide a flake. [CTest](https://cmake.org/cmake/help/latest/manual/ctest.1.html)
2. Compare isolated and suite runs with the same seed. Use ASan/UBSan for lifetime or arithmetic failures and a separate TSan build for races.
3. Reduce to a minimal reproducer.
4. Fix root cause, then run the full suite.

Classify the failure before deep debugging: timing/race, lifetime, order dependence, environment leak, or undefined behavior.

---

## Linux / macOS

### gdb

```sh
gdb ./test_foo
(gdb) run --gtest_filter=Suite.TestName
(gdb) bt
(gdb) frame 2
(gdb) print val
(gdb) watch *ptr      # break on write
```

### lldb

```sh
lldb ./test_foo -- --gtest_filter=Suite.TestName
(lldb) r
(lldb) bt
(lldb) p val
```

### Valgrind (Linux)

```sh
valgrind --tool=memcheck --leak-check=full --error-exitcode=1 \
  ./test_foo --gtest_filter=Suite.TestName
```

### perf (Linux — performance regression hunting)

```sh
perf stat ./test_suite
perf record -g ./test_suite && perf report
```

---

## Windows — MinGW

```sh
# Build with debug info (MinGW)
x86_64-w64-mingw32-g++ -std=c++20 -g -O0 -o test_foo.exe test_foo.cpp

# Inspect imports/exports
objdump -p test_foo.exe | grep -A20 'Import'
objdump -d -M intel test_foo.exe
nm --demangle test_foo.exe | grep 'T '

# Run under gdb (MinGW gdb.exe)
gdb test_foo.exe
(gdb) run --gtest_filter=Suite.TestName
(gdb) bt
```

---

## Windows — Visual Studio / MSVC

Build in Debug configuration:

```sh
# Visual Studio is multi-config: select Debug at build and test time.
cmake -S . -B build
cmake --build build --config Debug
ctest --test-dir build -C Debug --no-tests=error --output-on-failure
```

Or with MSVC flags:

```sh
cl /std:c++20 /EHsc /Zi /Od /RTC1 /Fdtest_foo_compile.pdb test_foo.cpp
```

`/RTC1`: stack overruns + uninitialized locals at runtime.

### dumpbin (MSVC toolchain)

```sh
dumpbin /headers  test_foo.exe
dumpbin /imports  test_foo.exe
dumpbin /disasm   test_foo.exe
dumpbin /symbols  test_foo.obj
```

### VS Debugger

- Attach to test process from **Test Explorer** (“Debug selected tests”).
- Use **Breakpoints** + **Locals** window to inspect state.
- **Diagnostic Tools**: memory/CPU snapshot during test run.
- **Memory window** (Debug → Windows → Memory): inspect raw bytes at pointer.

### WinDbg

```sh
# Run and auto-analyze crash
windbg -c "g; !analyze -v; q" test_foo.exe
# Break on C++ exception
windbg -c "sxe eh; g; k; q" test_foo.exe
```

---

## Sanitizer env variables

```sh
# ASan: stop at the first detected error
ASAN_OPTIONS=halt_on_error=1 ./test_foo
# UBSan: halt and print stack
UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1 ./test_foo
# TSan: verbose race reports
TSAN_OPTIONS=verbosity=1 ./test_foo
```

## Fast minimization tactics

- Disable unrelated suites and run one binary repeatedly.
- Freeze randomness and wall-clock dependencies.
- Remove non-essential fixture setup until failure disappears.
- Bisect recent test/production changes when reproduction is unstable.
