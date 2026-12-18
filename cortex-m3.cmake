set(TOOLCHAIN_PREFIX arm-none-eabi-)
set(CMAKE_SYSTEM_NAME Generic)
set(CMAKE_SYSTEM_PROCESSOR ARM)

# CPU flags optimized for Cortex-M3 performance
# -mcpu: Target Cortex-M3 with optimized instruction scheduling
# -mthumb: Use Thumb instruction set (16/32-bit mixed for code density)
# Note: M3 has no FPU but supports unaligned access
set(MCU_ARCH cortex-m3)
set(CPU_FLAGS
    -mcpu=${MCU_ARCH}
    -mthumb
   )
set(SPEC_FLAGS --specs=nano.specs)

include(${CMAKE_CURRENT_LIST_DIR}/toolchain-gnu.cmake)
