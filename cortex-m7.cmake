set(TOOLCHAIN_PREFIX arm-none-eabi-)
set(CMAKE_SYSTEM_NAME Generic)
set(CMAKE_SYSTEM_PROCESSOR ARM)

# CPU flags optimized for Cortex-M7F performance
# -mcpu: Target Cortex-M7 with optimized instruction scheduling
# -mfloat-abi=hard: Use hardware FPU with direct FP register passing (faster than soft float)
# -mfpu: Enable double-precision FPU instructions (M7 supports both single and double precision)
# -mthumb: Use Thumb instruction set (16/32-bit mixed for code density)
set(MCU_ARCH cortex-m7)
set(CPU_FLAGS
    -mcpu=${MCU_ARCH}
    -mfloat-abi=hard
    -mfpu=fpv5-d16
    -mthumb
   )
set(SPEC_FLAGS --specs=nano.specs)

include(${CMAKE_CURRENT_LIST_DIR}/toolchain-gnu.cmake)
