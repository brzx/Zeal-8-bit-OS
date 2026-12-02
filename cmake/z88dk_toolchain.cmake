set(CMAKE_MODULE_PATH "$ENV{ZOS_PATH}/cmake/Modules" ${CMAKE_MODULE_PATH})

set(CMAKE_SYSTEM_NAME Generic)

# Disable C/C++ compilers
set(CMAKE_C_COMPILER "" CACHE INTERNAL "")
set(CMAKE_CXX_COMPILER "" CACHE INTERNAL "")
set(CMAKE_C_COMPILER_WORKS TRUE CACHE INTERNAL "")
set(CMAKE_CXX_COMPILER_WORKS TRUE CACHE INTERNAL "")

# ASM compiler settings - all cached!
set(CMAKE_ASM_COMPILER z88dk-z80asm)
set(CMAKE_ASM_COMPILER_ID Z88DK)

# Disable dependency generation
set(CMAKE_DEPENDS_USE_COMPILER FALSE)

set(CMAKE_ASM_FLAGS_INIT "-I$ENV{ZOS_PATH}/sdk/z88dk-z80asm/")

# 1. 确保模块路径可用
list(PREPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_LIST_DIR}/Modules")

set(CMAKE_SYSTEM_NAME ZOS)
set(CMAKE_SYSTEM_PROCESSOR z80)

# 2. 原仓库用于让 zos_init.cmake 识别工具链类型的关键变量（请根据 git diff 确认具体变量名并保留）
set(ZOS_TOOLCHAIN "z88dk" CACHE STRING "" FORCE)

# 3. 兼容查找 z88dk-z80asm（Snap 版）和 z80asm（源码编译版）
find_program(Z88DK_Z80ASM_EXECUTABLE
    NAMES z88dk-z80asm z80asm
    HINTS
        "${Z88DK_PATH}/bin"
        "$ENV{Z88DK_PATH}/bin"
        "/snap/z88dk/current/bin"
        "/usr/local/share/z88dk/bin"
)

if(NOT Z88DK_Z80ASM_EXECUTABLE)
    message(FATAL_ERROR "Could not find z88dk-z80asm or z80asm!")
endif()

# 4. 强制指定汇编器及 ID，防止 CMake 4.x 回退到默认 GNU 规则（-o / -c）
set(CMAKE_ASM_COMPILER "${Z88DK_Z80ASM_EXECUTABLE}" CACHE FILEPATH "Z88DK Z80 Assembler" FORCE)
set(CMAKE_ASM_COMPILER_ID "Z88DK" CACHE STRING "ASM Compiler ID" FORCE)
set(CMAKE_ASM_COMPILER_FORCED TRUE)
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)

# 自动添加 Zeal 8-bit OS SDK 的 z88dk-z80asm 系统头文件目录（包含 zos_sys.asm 等）
if(DEFINED ZOS_PATH AND NOT "${ZOS_PATH}" STREQUAL "")
    include_directories("${ZOS_PATH}/sdk/z88dk-z80asm")
elseif(DEFINED ENV{ZOS_PATH} AND NOT "$ENV{ZOS_PATH}" STREQUAL "")
    include_directories("$ENV{ZOS_PATH}/sdk/z88dk-z80asm")
endif()

