
# Copyright 2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause

cmake_minimum_required(VERSION 3.22.0)

include(${SdkRootDirPath}/cmake/extension/mcux.cmake)

project(hello_world LANGUAGES C CXX ASM PROJECT_BOARD_PORT_PATH ${board_root}/${board}/demo_apps/hello_world)

include(${SdkRootDirPath}/CMakeLists.txt)

mcux_add_source(
    SOURCES hello_world.c
)
include(${SdkRootDirPath}/${board_root}/${board}/demo_apps/hello_world/reconfig.cmake OPTIONAL)

mcux_convert_binary(BINARY ${APPLICATION_BINARY_DIR}/${MCUX_SDK_PROJECT_NAME}.bin)

set(THREADX_DIR "/home/user/projects/imx95-bsp/threadx")
set(THREADX_ARCH "cortex_m7")
set(THREADX_TOOLCHAIN "gnu")
add_subdirectory(${THREADX_DIR} ${CMAKE_BINARY_DIR}/threadx)
target_link_libraries(${MCUX_SDK_PROJECT_NAME} PRIVATE threadx)
target_sources(${MCUX_SDK_PROJECT_NAME} PRIVATE ${CMAKE_CURRENT_LIST_DIR}/tx_initialize_low_level.S)
