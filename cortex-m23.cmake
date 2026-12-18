set(TOOLCHAIN_PREFIX arm-none-eabi-)
set(CMAKE_SYSTEM_NAME Generic)
set(CMAKE_SYSTEM_PROCESSOR ARM)

# CPU flags optimized for Cortex-M23 performance
# -mcpu: Target Cortex-M23 with optimized instruction scheduling (ARMv8-M baseline with TrustZone)
# -mthumb: Use Thumb instruction set (16-bit for code density)
# Note: M23 has no FPU, no unaligned access support, but includes TrustZone security
set(MCU_ARCH cortex-m23)
set(CPU_FLAGS
    -mcpu=${MCU_ARCH}
    -mthumb
   )
set(SPEC_FLAGS --specs=nano.specs)

include(${CMAKE_CURRENT_LIST_DIR}/toolchain-gnu.cmake)
