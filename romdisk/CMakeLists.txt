if (NOT CONFIG_ENABLE_ROMDISK)
    return()
endif()

if(NOT DEFINED CONFIG_ROMDISK_OFFSET_PAGES)
    message(FATAL_ERROR "Configuration option ROMDISK_OFFSET_PAGES was not found, please remove os.conf file and retry")
endif()

# Create a ROM image that will contain the OS image and the romdisk
#
# Arguments: name of the file ROM image to flash
function(zos_create_rom_image)
    cmake_parse_arguments(ARG "IGNORE_HIDDEN" "OUTPUT;DISK_OFFSET" "FILES" ${ARGN})

    if(NOT ARG_OUTPUT OR NOT ARG_DISK_OFFSET)
        message(FATAL_ERROR "Parameters OUTPUT and DISK_OFFSET and must be provided to zos_create_rom_image.")
    endif()

    # Create a custom target for the romdisk
    set(ROMDISKFILE "${CMAKE_BINARY_DIR}/disk.img")

    if (ARG_IGNORE_HIDDEN)
        set(SKIP_HIDDEN "--skip-hidden")
    endif()

    # Pack the romdisk with the init.bin binary and the extra files
        # 兼容空格、逗号、分号分隔的文件列表，统一拆分为独立路径
    set(_CLEAN_FILES "")
    foreach(_item IN LISTS ARG_FILES)
        string(REPLACE " " ";" _sub_items "${_item}")
        string(REPLACE "," ";" _sub_items "${_sub_items}")
        foreach(_f IN LISTS _sub_items)
            if(NOT "${_f}" STREQUAL "")
                list(APPEND _CLEAN_FILES "${_f}")
            endif()
        endforeach()
    endforeach()

    # Pack the romdisk with the init.bin binary and the extra files
    add_custom_target(romdisk ALL
        COMMAND ${CMAKE_COMMAND} -E echo "Packing ${_CLEAN_FILES}"
        COMMAND ${PYTHON} ${TOOLS_PATH}/pack.py ${SKIP_HIDDEN} ${ROMDISKFILE} ${_CLEAN_FILES}
        DEPENDS ${_CLEAN_FILES}
        COMMAND_EXPAND_LISTS
        COMMENT "Pack the romdisk"
    )

    # Create a custom target for the final ROM image
    add_custom_command(
        OUTPUT  ${ARG_OUTPUT}
        COMMAND ${PYTHON} ${TOOLS_PATH}/concat.py
                ${ARG_OUTPUT}
                0x0000 $<TARGET_FILE:${OS_TARGET}>
                ${ARG_DISK_OFFSET} ${ROMDISKFILE}
        DEPENDS $<TARGET_FILE:${OS_TARGET}> ${ROMDISKFILE}
        COMMENT "Create the OS image with disk"
    )
    add_custom_target(os_image ALL DEPENDS ${ARG_OUTPUT})
endfunction()

# Generate init.bin if selected from the configuration
if(CONFIG_ROMDISK_INCLUDE_INIT_BIN)
    set(cmake_args "")

    if (CONFIG_INITBIN_ENABLE_COREUTILS)
        list(APPEND cmake_args "-DCONFIG_INITBIN_ENABLE_COREUTILS=1")
    endif()

    include(ExternalProject)

    # 1. 保留原有的 ${cmake_args}，并透传 ZOS_PATH、工具链与模块路径
        ExternalProject_Add(init_bin
        SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/init"
        BINARY_DIR "${CMAKE_CURRENT_BINARY_DIR}/init"
        CONFIGURE_COMMAND
            ${CMAKE_COMMAND} -E env "ZOS_PATH=${ZOS_PATH}"
            ${CMAKE_COMMAND}
                -S "${CMAKE_CURRENT_SOURCE_DIR}/init"
                -B "${CMAKE_CURRENT_BINARY_DIR}/init"
                ${cmake_args}
                -DZOS_PATH=${ZOS_PATH}
                -DZOS_TOOLCHAIN=z88dk
                -DCMAKE_TOOLCHAIN_FILE=${CMAKE_TOOLCHAIN_FILE}
                -DCMAKE_MODULE_PATH=${ZOS_PATH}/cmake/Modules
        BUILD_COMMAND
            ${CMAKE_COMMAND} -E env "ZOS_PATH=${ZOS_PATH}"
            ${CMAKE_COMMAND} --build "${CMAKE_CURRENT_BINARY_DIR}/init"
        INSTALL_COMMAND ""
        BUILD_ALWAYS TRUE
    )

    # 2. 路径与上方 BINARY_DIR 保持一致（无多余的 /build 层级）
    set(INITBINFILE "${CMAKE_CURRENT_BINARY_DIR}/init/init.bin")
endif()

# 3. 放在 if 外层：解析 os.conf 中的额外 romdisk 文件（兼容空格、逗号、分号分隔）
set(ROMDISK_EXTRA_FILES_LIST "")
if(DEFINED CONFIG_ROMDISK_EXTRA_FILES AND NOT "${CONFIG_ROMDISK_EXTRA_FILES}" STREQUAL "")
    string(REPLACE " " ";" _tmp_files "${CONFIG_ROMDISK_EXTRA_FILES}")
    string(REPLACE "," ";" _tmp_files "${_tmp_files}")
    foreach(_f IN LISTS _tmp_files)
        if(NOT "${_f}" STREQUAL "")
            list(APPEND ROMDISK_EXTRA_FILES_LIST "${_f}")
        endif()
    endforeach()
endif()

# Calculate the offset of the ROMDISK given the 16KB-block distance configuration
math(EXPR ROMDISK_OFFSET "${CONFIG_ROMDISK_OFFSET_PAGES} * 0x4000")

if(CONFIG_ROMDISK_OFFSET_PAGES LESS 0)
    # Only values that put the romdisk AFTER the kernel for now
    message(WARNING "Generating an image where the romdisk is before the kernel is currently not supported.\n"
                    "Only the OS binary will be generated.")
else()
    if(CONFIG_ROMDISK_OFFSET_PAGES EQUAL 0)
        message(WARNING "ROMDISK page offset cannot be 0! Automatically setting it to 1.")
        set(ROMDISK_OFFSET "16384")
    endif()

    set(files_to_include_str "")
    if (ENV{EXTRA_ROMDISK_FILES})
        string(APPEND files_to_include_str
                      "\n      From environment variable: $ENV{EXTRA_ROMDISK_FILES}")
    endif()
    if (ROMDISK_EXTRA_FILES_LIST)
        string(APPEND files_to_include_str
                      "\n      From configuration: ${ROMDISK_EXTRA_FILES_LIST}")
    endif()

    if (NOT files_to_include_str STREQUAL "")
        message(STATUS "Files to include in the romdisk:${files_to_include_str}")
    endif()

    # Pass the parameter IGNORE_HIDDEN if the CONFIG_ROMDISK_IGNORE_HIDDEN is set
    if (CONFIG_ROMDISK_IGNORE_HIDDEN)
        set(IGNORE_HIDDEN "IGNORE_HIDDEN")
    endif()

    # 4. 使用拆分后的 ${ROMDISK_EXTRA_FILES_LIST} 传入 FILES
    zos_create_rom_image(OUTPUT      "${CMAKE_BINARY_DIR}/os_with_romdisk.img"
                         FILES       ${INITBINFILE} $ENV{EXTRA_ROMDISK_FILES} ${ROMDISK_EXTRA_FILES_LIST}
                         DISK_OFFSET "${ROMDISK_OFFSET}"
                         ${IGNORE_HIDDEN}
    )
endif()

