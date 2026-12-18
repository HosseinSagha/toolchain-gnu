set(TOOLCHAIN_PREFIX arm-none-eabi-)
set(CMAKE_SYSTEM_NAME Generic)
set(CMAKE_SYSTEM_PROCESSOR ARM)

# CPU flags optimized for Cortex-M0+ performance
# -mcpu: Target Cortex-M0+ with optimized instruction scheduling
# -mthumb: Use Thumb instruction set (16-bit for code density)
# Note: M0+ has no FPU, no unaligned access support, but is more power-efficient than M0
set(MCU_ARCH cortex-m0plus)
set(CPU_FLAGS
    -mcpu=${MCU_ARCH}
    -mthumb
   )
set(SPEC_FLAGS --specs=nano.specs)

include(${CMAKE_CURRENT_LIST_DIR}/toolchain-gnu.cmake)
