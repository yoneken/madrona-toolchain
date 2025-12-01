include("${CMAKE_CURRENT_LIST_DIR}/llvm-common.cmake")

set(LLVM_TARGETS_TO_BUILD "AArch64;X86" CACHE STRING "")

set(LLVM_INSTALL_TOOLCHAIN_ONLY ON CACHE BOOL "")
set(LLVM_CREATE_XCODE_TOOLCHAIN ON CACHE BOOL "")

# On ARM64 Linux, build compiler-rt builtins only and disable sanitizer-style runtimes
if (NOT APPLE AND CMAKE_SYSTEM_PROCESSOR MATCHES "aarch64|AARCH64|ARM64")
    # Ensure only libcxx-related runtimes + compiler-rt builtins are enabled
    set(LLVM_ENABLE_RUNTIMES "compiler-rt;libcxx;libcxxabi;libunwind" CACHE STRING "" FORCE)
    set(LLVM_RUNTIME_TARGETS "" CACHE STRING "" FORCE)
    # Ensure libunwind builds both shared and static so clang's implicit -lunwind links succeed
    set(LIBUNWIND_ENABLE_SHARED ON CACHE BOOL "" FORCE)
    set(LIBUNWIND_ENABLE_STATIC ON CACHE BOOL "" FORCE)
    # Re-enable compiler-rt builtins (required for libclang_rt.builtins.a)
    set(COMPILER_RT_BUILD ON CACHE BOOL "" FORCE)
    set(COMPILER_RT_BUILD_BUILTINS ON CACHE BOOL "" FORCE)
    set(COMPILER_RT_BUILD_SANITIZERS OFF CACHE BOOL "" FORCE)
    set(COMPILER_RT_BUILD_XRAY OFF CACHE BOOL "" FORCE)
    set(COMPILER_RT_BUILD_PROFILE OFF CACHE BOOL "" FORCE)
    set(COMPILER_RT_BUILD_MEMPROF OFF CACHE BOOL "" FORCE)
    set(COMPILER_RT_ENABLE_EXPERIMENTAL OFF CACHE BOOL "" FORCE)
endif()

# Slows down clang startup quite a bit
#set(LLVM_BUILD_LLVM_DYLIB ON CACHE BOOL "")
#set(LLVM_LINK_LLVM_DYLIB ON CACHE BOOL "")
#set(LLVM_DYLIB_COMPONENTS "all" CACHE STRING "")
#set(CLANG_LINK_CLANG_DYLIB ON CACHE BOOL "")

set(LIBCXX_INSTALL_HEADERS ON CACHE BOOL "")
set(LIBCXX_INSTALL_LIBRARY ON CACHE BOOL "")
set(LIBCXXABI_INSTALL_HEADERS ON CACHE BOOL "")

if (APPLE OR WIN32)
    set(LIBUNWIND_INSTALL_LIBRARY OFF CACHE BOOL "")
else()
    # libunwind seems to be linked unconditionally on linux even when no
    # exceptions are used. Need to install the library even though we don't 
    # install libcxx so the compiler isn't broken for cmake checks
    set(LIBUNWIND_INSTALL_LIBRARY ON CACHE BOOL "")
endif()

if (APPLE)
    # macOS universal build fails with LTO due to mixed LLVM IR and MachO
    # .o files in libLLVMSupport.a. This option disables those assembly files
    # with no other impact currently (LLVM 15) than slightly reduced x86 perf.
    set(LLVM_DISABLE_ASSEMBLY_FILES ON CACHE BOOL "")
endif()

list(APPEND TOOLCHAIN_TOOLS
    dsymutil
    llvm-ar
    llvm-cxxfilt
    llvm-nm
    llvm-objcopy
    llvm-lipo
    llvm-readelf
    llvm-readobj
    llvm-strip
    llvm-ranlib
    llvm-config
    llvm-dwarfdump
    llvm-profdata
    llvm-objdump
    llvm-cov
)

if (APPLE)
    list(APPEND TOOLCHAIN_TOOLS llvm-libtool-darwin)
endif()

set(LLVM_TOOLCHAIN_TOOLS ${TOOLCHAIN_TOOLS} CACHE STRING "")

set(LLVM_DISTRIBUTION_COMPONENTS
    clang
    lld
    LTO
    clang-apply-replacements
    clang-format
    clang-resource-headers
    clang-include-fixer
    clang-refactor
    clang-scan-deps
    clang-tidy
    clangd
    find-all-symbols
    Remarks
    builtins
    ${LLVM_TOOLCHAIN_TOOLS}
    CACHE STRING ""
)

# On ARM64 we intentionally rely only on libcxx runtimes (set earlier). If
# compiler-rt should be excluded, its build flags are already disabled; we
# avoid generator expressions here because they produce invalid component
# names for distribution logic.
