cmake_minimum_required(VERSION 3.20)
cmake_policy(VERSION 3.20...3.31)

# CMake 3.24 and newer don't use the mtimes from archives when extracting
# GMP in ExternalProject_Add(). This reverts that behaviour so that the
# mtimes in the archive are used. This is necessary because otherwise
# Make tries to rebuild the documentation that is already built, and
# this requires `makeinfo` which we don't want to require.
# TODO: Remove this when we bump the minimum CMake version to 3.24 and
# instead add DOWNLOAD_EXTRACT_TIMESTAMP TRUE to ExternalProject_Add().
if(POLICY CMP0135)
    cmake_policy(SET CMP0135 OLD)
endif()

# This sets -mmacosx-version-min. It must be done before project() (see the CMake docs).
set (CMAKE_OSX_DEPLOYMENT_TARGET 10.15)

include(cmake/project_version.cmake)
project(sail-riscv
  VERSION ${sail_riscv_release_version}
  HOMEPAGE_URL "https://github.com/riscv/sail-riscv"
)

option(BUILD_RELEASE "Make a release build." OFF)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED TRUE)
include(cmake/sail_required_version.cmake)

# Make users explicitly pick a build type so they don't get
# surprised when the default gives a very slow emulator.
if (NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    message(FATAL_ERROR "
No build type selected. You need to pass -DCMAKE_BUILD_TYPE=<type> in order to configure the build.
    * -DCMAKE_BUILD_TYPE=Release        - Optimized build with no debug info.
    * -DCMAKE_BUILD_TYPE=RelWithDebInfo - Optimized build with debug info.
    * -DCMAKE_BUILD_TYPE=Debug          - Unoptimized build with debug info.
    * -DCMAKE_BUILD_TYPE=MinSizeRel     - Optimized for size instead of speed.")
endif()

# Enable CTest
enable_testing()

# Export compile_commands.json for IDE support.
set(CMAKE_EXPORT_COMPILE_COMMANDS TRUE)

# Always use Position Independent Code. By default it is only used for
# shared libraries (which require it), but you also need it for static
# libraries if you link them into shared libraries.
# Generally it just simplifies everything for a negligible performance cost.
set(CMAKE_POSITION_INDEPENDENT_CODE TRUE)

# Enable clang-tidy.
option(ENABLE_CLANG_TIDY "Enable clang-tidy linting." OFF)
if (ENABLE_CLANG_TIDY)
    find_program(CLANG_TIDY_PATH clang-tidy REQUIRED)
endif()

# Enable link-time optimization globally. This allows the linker to inline
# Sail runtime helpers (eq_bits, add_bits_int, etc.) into the generated
# model code, which is the dominant cost in the simulator hot path.
# Disabled by default because it can make compile times worse.
option(ENABLE_LTO "Enable link-time optimization" FALSE)
if (ENABLE_LTO)
    include(CheckIPOSupported)
    check_ipo_supported(RESULT lto_supported OUTPUT lto_error)
    if (lto_supported)
        set(CMAKE_INTERPROCEDURAL_OPTIMIZATION TRUE)
        message(STATUS "LTO enabled")
    else()
        message(FATAL_ERROR "LTO requested but not supported: ${lto_error}")
    endif()
endif()

# Profile-guided optimization (PGO).
# Build once with PGO_GENERATE, run typical workloads for profiling,
# then build again with PGO_PROFILE.
# build_simulator_pgo.sh does all of these steps.
option(PGO_GENERATE "Build with instrumentation that collects a PGO profile" OFF)
set(PGO_PROFILE_DIR "${CMAKE_BINARY_DIR}/pgo-profile" CACHE PATH "Output directory for PGO_GENERATE profiles")
set(PGO_PROFILE "" CACHE PATH "PGO profile to use (a .profdata file for Clang, a profile directory for GCC)")
if (PGO_GENERATE AND PGO_PROFILE)
    message(FATAL_ERROR "PGO_GENERATE and PGO_PROFILE cannot be used together")
endif()
if (PGO_GENERATE)
    if (CMAKE_CXX_COMPILER_ID MATCHES "Clang")
        set(pgo_flags "-fprofile-instr-generate=${PGO_PROFILE_DIR}/%m.profraw")
    else()
        set(pgo_flags "-fprofile-generate=${PGO_PROFILE_DIR}")
    endif()
    add_compile_options(${pgo_flags})
    add_link_options(${pgo_flags})
    message(STATUS "PGO instrumentation enabled, profiles go to ${PGO_PROFILE_DIR}")
elseif (PGO_PROFILE)
    if (CMAKE_CXX_COMPILER_ID MATCHES "Clang")
        add_compile_options("-fprofile-instr-use=${PGO_PROFILE}")
    else()
        add_compile_options("-fprofile-use=${PGO_PROFILE}")
        # GCC 10 and later. Without it, code that training did not run is overly optimized for size at the expense of performance.
        include(CheckCXXCompilerFlag)
        check_cxx_compiler_flag(-fprofile-partial-training HAVE_PROFILE_PARTIAL_TRAINING)
        if (HAVE_PROFILE_PARTIAL_TRAINING)
            add_compile_options(-fprofile-partial-training)
        endif()
    endif()
    message(STATUS "PGO enabled with profile ${PGO_PROFILE}")
endif()

# Don't allow undefined symbols. This is generally a pain.
include(CheckLinkerFlag)

check_linker_flag(C "-Wl,--no-undefined" LINKER_SUPPORTS_NO_UNDEFINED)
if (LINKER_SUPPORTS_NO_UNDEFINED)
    add_link_options("-Wl,--no-undefined")
endif()

add_compile_options(-Wall -Wextra -Wno-sign-compare)
include(CheckCCompilerFlag)
check_c_compiler_flag(-Wimplicit-fallthrough HAVE_WIMPLICIT_FALLTHROUGH)

# Ensure we globally build with assertions enabled even in non-Debug
# builds, following the approach of LLVM in
#   llvm/cmake/modules/HandleLLVMOptions.cmake
string(TOUPPER "${CMAKE_BUILD_TYPE}" uppercase_CMAKE_BUILD_TYPE)
# On non-Debug builds cmake automatically defines NDEBUG; so
# explicitly undefine it:
if(NOT uppercase_CMAKE_BUILD_TYPE STREQUAL "DEBUG")
    add_compile_options($<$<OR:$<COMPILE_LANGUAGE:C>,$<COMPILE_LANGUAGE:CXX>>:-UNDEBUG>)
endif()

# Extra CMake files.
set(CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake/modules")

# This will change how the `find_library` calls work so they find
# the static version of libraries first. Unlike `-static` it won't
# link glibc statically, which is generally considered to be a bad idea.
option(STATIC "Prefer static versions of dependencies.")

if (STATIC)
    if (WIN32)
        list(INSERT CMAKE_FIND_LIBRARY_SUFFIXES 0 .lib .a)
    else()
        set(CMAKE_FIND_LIBRARY_SUFFIXES .a)

        check_linker_flag(CXX "-static-libstdc++" HAVE_STATIC_LIBSTDCXX)
        if (HAVE_STATIC_LIBSTDCXX)
            add_link_options(-static-libstdc++)
        endif()

        check_linker_flag(CXX "-static-libgcc" HAVE_STATIC_LIBGCC)
        if (HAVE_STATIC_LIBGCC)
            add_link_options(-static-libgcc)
        endif()
    endif()
endif()

# Global option for downloading C++ library dependencies.
# To prevent download of all dependencies (except GMP below), disable this option.
# (GMP is not yet included since it is needed for the `sail_runtime` target.)
option(DOWNLOAD_CPP_DEPENDENCIES "Download C++ build dependencies." ON)

# Don't use `REQUIRED` so that we can print custom help messages.
option(DOWNLOAD_GMP "Download libgmp and build the library locally instead of using a system installation" OFF)
# These are the main requirements.
if (DOWNLOAD_CPP_DEPENDENCIES AND DOWNLOAD_GMP)
    include(ExternalProject)
    # Build GMP with LTO when ENABLE_LTO is on, using the same toolchain and
    # IPO flags as the main project so the LTO bytecode is compatible.
    if (ENABLE_LTO)
        list(JOIN CMAKE_C_COMPILE_OPTIONS_IPO " " GMP_LTO_CFLAGS)
        list(JOIN CMAKE_C_LINK_OPTIONS_IPO " " GMP_LTO_LDFLAGS)
        set(GMP_EXTRA_CONFIGURE_ARGS
            "CFLAGS=-std=c11 -O3 ${GMP_LTO_CFLAGS}"
            "LDFLAGS=${GMP_LTO_LDFLAGS}"
            "CC=${CMAKE_C_COMPILER}"
            "CXX=${CMAKE_CXX_COMPILER}"
        )
    else()
        set(GMP_EXTRA_CONFIGURE_ARGS "CFLAGS=-std=c11")
    endif()
    ExternalProject_Add(
        gmp
        URL https://ftp.gnu.org/gnu/gmp/gmp-6.3.0.tar.xz https://gmplib.org/download/gmp/gmp-6.3.0.tar.xz https://ftpmirror.gnu.org/gnu/gmp/gmp-6.3.0.tar.xz
        URL_HASH SHA256=a3c2b80201b89e68616f4ad30bc66aee4927c3ce50e33929ca819d5c43538898
        INSTALL_DIR ${CMAKE_CURRENT_BINARY_DIR}/gmp
        CONFIGURE_COMMAND "<SOURCE_DIR>/configure"
            "--prefix=<INSTALL_DIR>"
            --disable-shared
            --enable-static
            --with-pic
            # Newer compilers default to C23 which causes GMP build errors.
            ${GMP_EXTRA_CONFIGURE_ARGS}
        # The libgmp.a output is created by the install step but since GMP::GMP
        # depends on the entire ExternalProject build, we can pretend it is
        # created by the build.
        # TODO: Once we depend on CMake 3.26, use INSTALL_BYPRODUCTS
        BUILD_BYPRODUCTS "<INSTALL_DIR>/lib/libgmp.a"
    )

    ExternalProject_Get_property(gmp INSTALL_DIR)
    add_library(GMP::GMP STATIC IMPORTED GLOBAL)
    # Work around `Imported target "GMP::GMP" includes non-existent path`.
    # See https://gitlab.kitware.com/cmake/cmake/-/issues/15052
    file(MAKE_DIRECTORY ${INSTALL_DIR}/include)
    set_target_properties(GMP::GMP PROPERTIES
            IMPORTED_LOCATION "${INSTALL_DIR}/lib/libgmp.a"
            INTERFACE_INCLUDE_DIRECTORIES "${INSTALL_DIR}/include")
    add_dependencies(GMP::GMP gmp)
else()
    find_package(GMP)
    if (NOT GMP_FOUND)
        set(download_gmp "setting -DDOWNLOAD_GMP=TRUE to use a local build of GMP instead of a system library")
        if (APPLE)
            message(FATAL_ERROR "GMP not found. Try 'brew install gmp' or ${download_gmp}.")
        elseif (UNIX)
            message(FATAL_ERROR "GMP not found. Try 'sudo apt install libgmp-dev' or 'sudo dnf install gmp-devel' or ${download_gmp}.")
        else()
            message(FATAL_ERROR "GMP not found. Try ${download_gmp}")
        endif()
    endif()
endif()

find_program(SAIL_BIN "sail")
if (NOT SAIL_BIN)
    message(FATAL_ERROR "Sail not found. See README.md for installation instructions.")
endif()
message(STATUS "Found sail: ${SAIL_BIN}")

# Set sail_dir to Sail's library directory for use in build rules
execute_process(
    COMMAND ${SAIL_BIN} --dir
    OUTPUT_VARIABLE sail_dir
    OUTPUT_STRIP_TRAILING_WHITESPACE
    COMMAND_ERROR_IS_FATAL ANY
)
message(STATUS "Sail library directory: ${sail_dir}")

option(COVERAGE "Compile with Sail coverage collection enabled.")

include(GNUInstallDirs)

# Third party dependencies.
add_subdirectory("dependencies")

# Sail C runtime.
add_subdirectory("sail_runtime")

# Sail configuration
add_subdirectory("config")

# Sail model generated C code.
add_subdirectory("model")

# Emulator binary.
add_subdirectory("c_emulator")

# Lean emulator
add_subdirectory("lean_emulator")

# Old pre-compiled riscv-tests & first-party tests.
add_subdirectory("test")

# Handwritten support files for provers
add_subdirectory("handwritten_support")

# Convenience targets.
add_custom_target(csim DEPENDS sail_riscv_sim)
add_custom_target(check DEPENDS generated_model_rv)

# TODO: Add `interpret` target.

# Release packaging.
include(cmake/packaging.cmake)
