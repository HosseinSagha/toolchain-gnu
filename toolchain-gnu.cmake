# ==============================================================================
# 1. Toolchain Discovery & Binutils
# ==============================================================================
option(TOOLCHAIN_RTOS "Target an RTOS (thread-safe statics, __cxa_atexit) instead of bare-metal" OFF)

if (NOT DEFINED TOOLCHAIN_VER)
    set(TOOLCHAIN_VER 16.2.1 CACHE STRING "GNU toolchain version (e.g. <TOOLCHAIN_PREFIX>gcc-<ver>)")
endif ()

# Default to Release
if (NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Choose the type of build." FORCE)
endif ()

set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)

# Ensure compiler identification and try_compile probes use the target MCU ABI
string(JOIN " " _TARGET_INIT_FLAGS ${CPU_FLAGS} ${SPEC_FLAGS})
set(CMAKE_C_FLAGS_INIT "${_TARGET_INIT_FLAGS}")
set(CMAKE_CXX_FLAGS_INIT "${_TARGET_INIT_FLAGS}")
set(CMAKE_ASM_FLAGS_INIT "${_TARGET_INIT_FLAGS}")
unset(_TARGET_INIT_FLAGS)

# Cross-compile: programs come from the host; libraries, headers and packages only from the root path
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)

find_program(TOOLCHAIN_VER_GCC
             NAMES ${TOOLCHAIN_PREFIX}gcc-${TOOLCHAIN_VER}
             NO_CACHE
             REQUIRED
            )
cmake_path(GET TOOLCHAIN_VER_GCC PARENT_PATH TOOLCHAIN_DIR)

find_program(CMAKE_C_COMPILER ${TOOLCHAIN_PREFIX}gcc HINTS ${TOOLCHAIN_DIR} NO_DEFAULT_PATH NO_CACHE REQUIRED)
set(CMAKE_ASM_COMPILER ${CMAKE_C_COMPILER})
find_program(CMAKE_CXX_COMPILER ${TOOLCHAIN_PREFIX}g++ HINTS ${TOOLCHAIN_DIR} NO_DEFAULT_PATH NO_CACHE REQUIRED)
find_program(CMAKE_AR ${TOOLCHAIN_PREFIX}gcc-ar HINTS ${TOOLCHAIN_DIR} NO_DEFAULT_PATH NO_CACHE REQUIRED)
find_program(CMAKE_NM ${TOOLCHAIN_PREFIX}gcc-nm HINTS ${TOOLCHAIN_DIR} NO_DEFAULT_PATH NO_CACHE REQUIRED)
find_program(CMAKE_RANLIB ${TOOLCHAIN_PREFIX}gcc-ranlib HINTS ${TOOLCHAIN_DIR} NO_DEFAULT_PATH NO_CACHE REQUIRED)
find_program(CMAKE_OBJCOPY ${TOOLCHAIN_PREFIX}objcopy HINTS ${TOOLCHAIN_DIR} NO_DEFAULT_PATH NO_CACHE REQUIRED)
find_program(CMAKE_OBJDUMP ${TOOLCHAIN_PREFIX}objdump HINTS ${TOOLCHAIN_DIR} NO_DEFAULT_PATH NO_CACHE REQUIRED)
find_program(CMAKE_SIZE_UTIL ${TOOLCHAIN_PREFIX}size HINTS ${TOOLCHAIN_DIR} NO_DEFAULT_PATH NO_CACHE REQUIRED)

# ==============================================================================
# 2. Language Standards & Default Flag Resets
# ==============================================================================
set(CMAKE_C_STANDARD 23)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_C_EXTENSIONS ON)
set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS ON)

# Clear default CMake config flag strings so nothing hidden overrides our lists
set(CMAKE_C_FLAGS_DEBUG "" CACHE STRING "" FORCE)
set(CMAKE_C_FLAGS_RELEASE "" CACHE STRING "" FORCE)
set(CMAKE_CXX_FLAGS_DEBUG "" CACHE STRING "" FORCE)
set(CMAKE_CXX_FLAGS_RELEASE "" CACHE STRING "" FORCE)
set(CMAKE_ASM_FLAGS_DEBUG "" CACHE STRING "" FORCE)
set(CMAKE_ASM_FLAGS_RELEASE "" CACHE STRING "" FORCE)

# ==============================================================================
# 3. Compiler, Warning & Linker Flag Definitions
# ==============================================================================
set(DEBUG_OPTIM_FLAG -O0)
set(RELEASE_OPTIM_FLAG -O2)
set(DEBUG_INFO_FLAG -g3)

# Helper macro to pack a CMake list safely inside a single generator expression
macro(pack_genex_list OUT_VAR)
    string(REPLACE ";" "$<SEMICOLON>" ${OUT_VAR} "${ARGN}")
endmacro()

# Assembler flags
set(ASM_OPTIONS
    -D__ASSEMBLY__
    -x
    assembler-with-cpp
   )

# Assembler warning flags (preprocessor warnings + assembler warnings as errors)
set(ASM_WARNING_OPTIONS
    -Wall
    -Wextra
    -Werror
    -Wbidi-chars=any
    -Wdate-time
    -Wmissing-include-dirs
    -Wmultichar
    -Wnormalized=nfc
    -Wundef
    -Wa,--fatal-warnings
   )
pack_genex_list(ASM_GENEX ${ASM_OPTIONS} ${ASM_WARNING_OPTIONS})

# Debug-only shared flags
set(DEBUG_CODEGEN_FLAGS
    ${DEBUG_OPTIM_FLAG}
   )
pack_genex_list(DEBUG_CODEGEN_GENEX ${DEBUG_CODEGEN_FLAGS})

# Release-only shared flags
set(RELEASE_CODEGEN_FLAGS
    ${RELEASE_OPTIM_FLAG}
    # Interprocedural optimisation (enhanced by LTO)
    -fipa-pta
    -fno-semantic-interposition
    # Link time optimisation. Serial on purpose: parallel LTO makes GCC spawn MSYS make, which
    # intermittently fails on Windows, and it gives no speed-up on this project.
    # A single partition avoids the "serial compilation of N LTRANS jobs" warning
    -fdevirtualize-at-ltrans
    -flto=1
    -flto-partition=one
    -fuse-linker-plugin
    # Selected O3-level optimisation flags
    -fgcse-after-reload
    -fipa-cp-clone
    -floop-interchange
    -floop-unroll-and-jam
    #-fpeel-loops
    -fpredictive-commoning
    -fsplit-loops
    -fsplit-paths
    -ftree-loop-distribution
    -ftree-partial-pre
    -funswitch-loops
    -fvect-cost-model=dynamic
    -fversion-loops-for-strides
   )
pack_genex_list(RELEASE_CODEGEN_GENEX ${RELEASE_CODEGEN_FLAGS})

# Shared flags needed by both compiler and LTO linker
set(SHARED_CODEGEN_FLAGS
    ${DEBUG_INFO_FLAG}
    -fdata-sections
    -ffunction-sections
    -fno-math-errno
    "$<$<CONFIG:Debug>:${DEBUG_CODEGEN_GENEX}>"
    "$<$<CONFIG:Release>:${RELEASE_CODEGEN_GENEX}>"
   )

# C-only compile flags
set(C_COMPILE_FLAGS
    # Add future C-only flags for both Debug and Release here
   )
pack_genex_list(C_COMPILE_GENEX ${C_COMPILE_FLAGS})

# C-only Debug compile flags
set(C_DEBUG_COMPILE_FLAGS
    -fanalyzer
    -Wno-analyzer-out-of-bounds
   )
pack_genex_list(C_DEBUG_COMPILE_GENEX ${C_DEBUG_COMPILE_FLAGS})

# C++ only compile flags
set(CXX_COMPILE_FLAGS
    -fconcepts-diagnostics-depth=20
   )

# Bare-metal: no threads, no dynamic atexit handlers. An RTOS provides both, so it skips these
if (NOT TOOLCHAIN_RTOS)
    list(APPEND CXX_COMPILE_FLAGS -fno-threadsafe-statics -fno-use-cxa-atexit)
endif ()

if (SPEC_FLAGS MATCHES nano\\.specs)
    list(APPEND CXX_COMPILE_FLAGS -fno-rtti -fno-exceptions)
else ()
    list(APPEND CXX_COMPILE_FLAGS -fexceptions)
endif ()
pack_genex_list(CXX_COMPILE_GENEX ${CXX_COMPILE_FLAGS})

# Compile flags
set(COMPILE_FLAGS
    ${SHARED_CODEGEN_FLAGS}
    "$<$<COMPILE_LANGUAGE:C>:${C_COMPILE_GENEX}>"
    "$<$<AND:$<COMPILE_LANGUAGE:C>,$<CONFIG:Debug>>:${C_DEBUG_COMPILE_GENEX}>"
    "$<$<COMPILE_LANGUAGE:CXX>:${CXX_COMPILE_GENEX}>"
    # Canonicalize paths before applying prefix maps (resolves Windows slashes & '..').
    # The maps themselves are set in the project's CMakeLists.txt
    -fcanon-prefix-map
    -fmessage-length=0
    "$<$<COMPILE_LANGUAGE:C,CXX>:-fstack-usage>"
   )

# C-only warning flags
set(C_WARNING_OPTIONS
    -Wbad-function-cast
    -Winit-self
    -Wjump-misses-init
    -Wmissing-prototypes
    -Wnested-externs
    -Wstrict-prototypes
    -Wunsuffixed-float-constants
   )
pack_genex_list(C_WARNING_GENEX ${C_WARNING_OPTIONS})

# C++-only warning flags
set(CXX_WARNING_OPTIONS
    -Waligned-new=all
    -Wcatch-value=3
    -Wclass-conversion
    -Wclass-memaccess
    -Wcomma-subscript
    -Wconditionally-supported
    -Wconversion-null
    -Wctor-dtor-privacy
    -Wdelete-incomplete
    -Wdelete-non-virtual-dtor
    -Wdeprecated-copy-dtor
    -Weffc++
    -Wextra-semi
    -Winaccessible-base
    -Winherited-variadic-ctor
    -Winit-list-lifetime
    -Wliteral-suffix
    -Wmismatched-tags
    -Wnoexcept
    -Wnon-template-friend
    -Wold-style-cast
    -Woverloaded-virtual
    -Wplacement-new=2
    -Wpmf-conversions
    -Wredundant-tags
    -Wregister
    -Wreorder
    -Wsign-promo
    -Wsized-deallocation
    -Wstrict-null-sentinel
    -Wsubobject-linkage
    -Wsuggest-final-methods
    -Wsuggest-final-types
    -Wsuggest-override
    -Wterminate
    -Wuseless-cast
    -Wvirtual-move-assign
    -Wvolatile
    -Wzero-as-null-pointer-constant
   )
pack_genex_list(CXX_WARNING_GENEX ${CXX_WARNING_OPTIONS})

# arm-none-eabi-gcc -Q --help=warning
set(WARNING_OPTIONS
    "$<$<COMPILE_LANGUAGE:C>:${C_WARNING_GENEX}>"
    "$<$<COMPILE_LANGUAGE:CXX>:${CXX_WARNING_GENEX}>"
    #-Waggregate-return
    -Wall
    -Walloc-zero
    -Walloca
    -Warith-conversion
    -Warray-bounds=2
    -Wattribute-alias=2
    -Wbidi-chars=any
    -Wcast-align
    -Wcast-qual
    -Wconversion
    -Wdangling-else
    -Wdate-time
    -Wdisabled-optimization
    -Wdouble-promotion
    -Wduplicated-branches
    -Wduplicated-cond
    -Werror
    -Wextra
    -Wfatal-errors
    -Wfloat-conversion
    -Wfloat-equal
    -Wformat=2
    -Wformat-diag
    -Wformat-overflow=2
    -Wformat-signedness
    -Wformat-truncation=2
    -Wimplicit-fallthrough=5
    -Winvalid-pch
    -Wlogical-op
    -Wmissing-declarations
    -Wmissing-include-dirs
    -Wmultichar
    -Wnormalized=nfc
    -Wnull-dereference
    -Wopenacc-parallelism
    -Wpacked
    -Wpacked-not-aligned
    #-Wpadded
    -Wpedantic
    -Wpointer-arith
    -Wredundant-decls
    -Wscalar-storage-order
    -Wshadow
    -Wshift-overflow=2
    -Wstrict-overflow=5
    -Wstringop-overflow=4
    -Wstringop-truncation
    -Wsuggest-attribute=cold
    -Wsuggest-attribute=const
    -Wsuggest-attribute=format
    -Wsuggest-attribute=malloc
    -Wsuggest-attribute=noreturn
    -Wsuggest-attribute=pure
    -Wswitch-default
    -Wswitch-enum
    -Wtrampolines
    -Wtrivial-auto-var-init
    -Wundef
    -Wunused-const-variable=2
    -Wunused-macros
    -Wuse-after-free=3
    -Wvector-operation-performance
    -Wvla
    -Wwrite-strings
   )
pack_genex_list(WARNING_GENEX ${WARNING_OPTIONS})

# Link options (Shared + Linker-only)
set(LINKER_OPTIONS
    ${SHARED_CODEGEN_FLAGS}
    LINKER:-cref
    LINKER:-gc-sections
    LINKER:-Map=$<TARGET_FILE_DIR:$<TARGET_PROPERTY:NAME>>/$<TARGET_FILE_BASE_NAME:$<TARGET_PROPERTY:NAME>>.map
    LINKER:-print-memory-usage
    LINKER:-sort-section=alignment
    LINKER:-u,_printf_float
    LINKER:-u,_scanf_float
   )

# ==============================================================================
# 4. Apply Flags (Skip during try_compile)
# ==============================================================================
get_property(IS_TRY_COMPILE GLOBAL PROPERTY IN_TRY_COMPILE)
if (NOT IS_TRY_COMPILE)
    # Preprocessor definitions
    add_compile_definitions(
            $<$<CONFIG:Debug>:DEBUG>
            $<$<CONFIG:Release>:NDEBUG>
                           )

    # Compile options (Compiler + Warnings)
    add_compile_options(
            ${COMPILE_FLAGS}
            "$<$<COMPILE_LANGUAGE:C,CXX>:${WARNING_GENEX}>"
            "$<$<COMPILE_LANGUAGE:ASM>:${ASM_GENEX}>"
                       )

    # Link options (Shared codegen + linker-only)
    add_link_options(
            ${LINKER_OPTIONS}
                    )
endif ()
