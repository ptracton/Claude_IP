cmake_minimum_required(VERSION 3.20)

# ---------------------------------------------------------------------------
# fifo_sync_<proto> firmware: register driver libfifo.a (one driver for the APB, AHB,
# AXI4-Lite and Wishbone versions). Cross-compile only: the toolchain is set before
# project() via -DCMAKE_TOOLCHAIN_FILE. Supported toolchain files
# (in ${IP_COMMON_PATH}/firmware/cmake/):
#   arm-cortex-m33.cmake
#   riscv32.cmake
# Host unit tests (firmware/test/) are built by verification/tools/fw_fifo.py, not here.
# ---------------------------------------------------------------------------
project(fifo_firmware C)

set(CMAKE_C_STANDARD 99)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_C_EXTENSIONS OFF)

# ---------------------------------------------------------------------------
# Derive a short architecture tag from the toolchain for output naming.
# ---------------------------------------------------------------------------
if(CMAKE_C_COMPILER MATCHES "arm-none-eabi")
    set(FIFO_ARCH_TAG "arm-cortex-m33")
elseif(CMAKE_C_COMPILER MATCHES "riscv")
    set(FIFO_ARCH_TAG "riscv32")
else()
    message(FATAL_ERROR
        "No recognised cross-compiler configured.\n"
        "Run cmake with a supported toolchain file:\n"
        "  -DCMAKE_TOOLCHAIN_FILE=<IP_COMMON_PATH>/firmware/cmake/arm-cortex-m33.cmake\n"
        "  -DCMAKE_TOOLCHAIN_FILE=<IP_COMMON_PATH>/firmware/cmake/riscv32.cmake\n"
    )
endif()

message(STATUS "fifo firmware target architecture: ${FIFO_ARCH_TAG}")

set(FIFO_WARN_FLAGS -Wall -Wextra -Werror -pedantic)

# ---------------------------------------------------------------------------
# Static library: libfifo.a -> firmware/lib/<arch>/libfifo.a
# include/: fifo.h, fifo_regs.h (generated), platform.h (link to the common stub);
# src/: fifo_access.h (accessors, private).
# ---------------------------------------------------------------------------
add_library(fifo STATIC src/fifo.c)

target_include_directories(fifo PUBLIC include PRIVATE src)

target_compile_options(fifo PRIVATE ${FIFO_WARN_FLAGS})

set_target_properties(fifo PROPERTIES
    ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_SOURCE_DIR}/lib/${FIFO_ARCH_TAG}"
)

# ---------------------------------------------------------------------------
# Example executable: off by default (a bare-metal link needs the board's startup file
# and linker script). Enable with -DFIFO_BUILD_EXAMPLE=ON when the board provides them.
# ---------------------------------------------------------------------------
option(FIFO_BUILD_EXAMPLE "Build the fifo_example bare-metal binary" OFF)

if(FIFO_BUILD_EXAMPLE)
    add_executable(fifo_example examples/fifo_example.c)
    target_link_libraries(fifo_example PRIVATE fifo)
    target_compile_options(fifo_example PRIVATE ${FIFO_WARN_FLAGS})
    set_target_properties(fifo_example PROPERTIES
        RUNTIME_OUTPUT_DIRECTORY "${CMAKE_SOURCE_DIR}/lib/${FIFO_ARCH_TAG}"
        OUTPUT_NAME "fifo_example-${FIFO_ARCH_TAG}"
    )
endif()
