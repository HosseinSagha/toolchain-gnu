# Toolchain-GNU

CMake GNU toolchain files for ARM Cortex-M microcontrollers (bare-metal or RTOS) and for host-native unit-test builds.

## Files

- `toolchain-gnu.cmake` — Base toolchain config: compiler discovery, C23/C++23, warning flags, optimisation/LTO flags, linker flags.
- `cortex-*.cmake` — Per-CPU Cortex-M configurations (M0/M0+/M3/M4/M7/M23/M33).
- `generic-32.cmake` / `generic-64.cmake` — Host-native GNU toolchains (MinGW on Windows, system gcc on Linux/macOS). Use for on-host unit tests.

The CPU files set `TOOLCHAIN_PREFIX`, `CPU_FLAGS` and `SPEC_FLAGS`, then include `toolchain-gnu.cmake`.

## Requirements

- CMake 3.24+
- A GNU toolchain whose **versioned** driver is on `PATH`, named `<TOOLCHAIN_PREFIX>gcc-<TOOLCHAIN_VER>`
  (e.g. `arm-none-eabi-gcc-16.2.1`). The remaining tools (`g++`, `gcc-ar`, `gcc-nm`, `gcc-ranlib`, `objcopy`, `objdump`, `size`)
  are taken from the same directory as that driver. Configuration fails if any of them is missing.

## Usage

Point `CMAKE_TOOLCHAIN_FILE` at the CPU file for your target. Pass it on the command line (or in a preset):

```bash
cmake -B build -DCMAKE_TOOLCHAIN_FILE=path/to/toolchain-gnu/cortex-m4.cmake
```

or set it in your project's `CMakeLists.txt` **before** `project()`:

```cmake
set(CMAKE_TOOLCHAIN_FILE ${CMAKE_CURRENT_LIST_DIR}/path/to/toolchain-gnu/cortex-m4.cmake)
project(my_app C CXX ASM)
```

Host-native unit tests (Linux/macOS/Windows):

```bash
cmake -B build -DCMAKE_TOOLCHAIN_FILE=path/to/toolchain-gnu/generic-64.cmake
```

## Options

| Variable | Default | Description |
| --- | --- | --- |
| `TOOLCHAIN_VER` | `16.2.1` (Cortex-M), `16.1.0` (generic) | GCC version used to locate `<TOOLCHAIN_PREFIX>gcc-<ver>`. Cached string; override with `-DTOOLCHAIN_VER=<ver>`. |
| `TOOLCHAIN_RTOS` | `OFF` | `OFF` = bare-metal, `ON` = RTOS. See [Bare-metal vs RTOS](#bare-metal-vs-rtos). |
| `TOOLCHAIN_PREFIX` | per CPU file | Tool name prefix, e.g. `arm-none-eabi-`. Set by the CPU files (see note below). |
| `CMAKE_BUILD_TYPE` | `Release` | Only `Debug` and `Release` are configured. Defaults to `Release` for single-config generators. |

```bash
# Different compiler version
cmake -B build -DCMAKE_TOOLCHAIN_FILE=cortex-m4.cmake -DTOOLCHAIN_VER=14.2.1

# Debug build
cmake -B build -DCMAKE_TOOLCHAIN_FILE=cortex-m4.cmake -DCMAKE_BUILD_TYPE=Debug
```

> **`TOOLCHAIN_PREFIX`:** each `cortex-*.cmake` sets it to `arm-none-eabi-` unconditionally, and `generic-*.cmake` set it
> to the MinGW prefix on Windows (empty elsewhere, i.e. the system `gcc`). To use a different prefix, edit the CPU file
> or create your own CPU file that sets `TOOLCHAIN_PREFIX`, `CPU_FLAGS` and `SPEC_FLAGS` and includes `toolchain-gnu.cmake`.

## Bare-metal vs RTOS

`TOOLCHAIN_RTOS` selects the C++ runtime assumptions.

| | Bare-metal (`OFF`, default) | RTOS (`ON`) |
| --- | --- | --- |
| `-fno-threadsafe-statics` | yes | no (statics are guarded for thread safety) |
| `-fno-use-cxa-atexit` | yes | no (`__cxa_atexit` is used for static destructors) |

When enabling the RTOS option your RTOS/libc port must provide the locking hooks (`__cxa_guard_*` locking, `__cxa_atexit`
support). Pass it on the command line, which is the most reliable way:

```bash
cmake -B build -DCMAKE_TOOLCHAIN_FILE=cortex-m7.cmake -DTOOLCHAIN_RTOS=ON
```

A normal `set(TOOLCHAIN_RTOS ON)` before `project()` also works when your `cmake_minimum_required` is 3.13 or newer.

## Exceptions and RTTI

If `SPEC_FLAGS` contains `nano.specs` (all Cortex-M files do) C++ is built with `-fno-rtti -fno-exceptions`.
Otherwise (e.g. the generic host builds) it is built with `-fexceptions`. This is independent of `TOOLCHAIN_RTOS`.

To use exceptions on a Cortex-M target, use a custom CPU file with a different `SPEC_FLAGS` (e.g. without `nano.specs`).

## What the toolchain applies

Applied to every target through `add_compile_options` / `add_link_options` (skipped during CMake's `try_compile` probes):

- **Languages:** C23 and C++23, GNU extensions on, standard required.
- **Definitions:** `DEBUG` (Debug) or `NDEBUG` (Release).
- **Debug:** `-O0 -g3`; C sources also get `-fanalyzer`.
- **Release:** `-O2 -g3`, LTO (`-flto=1`, single partition, serial on purpose), IPA and selected `-O3`-level optimisations.
- **Always:** `-ffunction-sections -fdata-sections -fno-math-errno -fstack-usage -fcanon-prefix-map`, a large
  set of warnings with `-Werror -Wfatal-errors`, and C++-only / C-only warning sets per language.
- **Assembler:** `-x assembler-with-cpp -D__ASSEMBLY__` with warnings as errors.
- **Linker:** the shared codegen flags (needed for LTO), `--gc-sections`, `--cref`, a `<target>.map` file next to the
  binary, `-print-memory-usage`, `-sort-section=alignment`, and `-u _printf_float -u _scanf_float` (float support in newlib-nano).
- **Probes:** `CMAKE_TRY_COMPILE_TARGET_TYPE` is `STATIC_LIBRARY` so no linker script is needed, and `CPU_FLAGS`/`SPEC_FLAGS` are
  passed via `CMAKE_<LANG>_FLAGS_INIT` so probes use the correct ABI.
- **Package/library search:** programs from the host, libraries/headers/packages only from the root path.

`CMAKE_{C,CXX,ASM}_FLAGS_{DEBUG,RELEASE}` are cleared so the lists above are the only source of flags. Use `CMAKE_<LANG>_FLAGS`
or `target_compile_options` for project-specific additions.

Because the warnings are strict and treated as errors, third-party sources may need
`set_source_files_properties(... COMPILE_OPTIONS -w)` or to be built as `SYSTEM` includes.

## Project responsibilities

- **Prefix maps:** `-fcanon-prefix-map` is set, but the actual `-ffile-prefix-map=` options belong in your `CMakeLists.txt`.
- **Linker script, startup code, and executable suffix** are not provided.
- **`CMAKE_OBJCOPY`, `CMAKE_OBJDUMP`, `CMAKE_SIZE_UTIL`** are defined for use in post-build commands, e.g.:

```cmake
add_custom_command(TARGET app POST_BUILD
    COMMAND ${CMAKE_OBJCOPY} -O binary $<TARGET_FILE:app> $<TARGET_FILE_BASE_NAME:app>.bin
    COMMAND ${CMAKE_SIZE_UTIL} $<TARGET_FILE:app>)
```
