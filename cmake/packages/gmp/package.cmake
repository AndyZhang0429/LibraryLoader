# GMP: arbitrary precision arithmetic (https://gmplib.org/)
# Upstream ships an autotools build only (no CMake project), so this recipe uses
# the "make" method with its own configure script.
#
# On Windows the configure script must target MinGW instead of the MSYS POSIX
# environment, so the compiler triplet is passed as --build/--host.

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM make)
set(PKG_VERSION "6.3.0")
set(PKG_LOCATE_HEADER "include/gmp.h")
set(PKG_LOCATE_GLOBS "lib*/libgmp.*" "lib*/gmp.lib")
set(PKG_URLS
    "https://gmplib.org/download/gmp/gmp-6.3.0.tar.xz"
    "https://ftp.gnu.org/gnu/gmp/gmp-6.3.0.tar.xz")

find_program(_GMP_BASH NAMES bash)
if(NOT _GMP_BASH)
    foreach(_candidate
            "D:/msys64/usr/bin/bash.exe"
            "C:/msys64/usr/bin/bash.exe"
            "C:/Program Files/Git/bin/bash.exe")
        if(EXISTS "${_candidate}")
            set(_GMP_BASH "${_candidate}")
            break()
        endif()
    endforeach()
endif()

if(_GMP_BASH)
    set(_gmp_configure
        "${CMAKE_COMMAND}" -E env
        "CC=${CMAKE_C_COMPILER}"
        "CXX=${CMAKE_CXX_COMPILER}"
        "MAKEINFO=true"
        "${_GMP_BASH}" "configure"
        "--prefix=${PKG_PREFIX}"
        "--enable-static" "--disable-shared"
        "--enable-cxx")

    if(WIN32 AND CMAKE_C_COMPILER)
        execute_process(
            COMMAND "${CMAKE_C_COMPILER}" -dumpmachine
            OUTPUT_VARIABLE _gmp_triplet
            OUTPUT_STRIP_TRAILING_WHITESPACE
            ERROR_QUIET)
        if(_gmp_triplet)
            list(APPEND _gmp_configure
                "--build=${_gmp_triplet}" "--host=${_gmp_triplet}")
        endif()
    endif()

    set(PKG_CONFIGURE_COMMAND ${_gmp_configure})
endif()

# Version of an install root; used before the package is declared so that an
# auto-discovered install outside the requested range can be rejected early.
function(pkg_gmp_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/gmp.h"
        "__GNU_MP_VERSION[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/gmp.h"
        "__GNU_MP_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/gmp.h"
        "__GNU_MP_VERSION_PATCHLEVEL[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_gmp_declare)
    if(TARGET gmp::gmp)
        return()
    endif()

    find_path(_GMP_INCLUDE_DIR gmp.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_GMP_LIBRARY NAMES gmp
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)
    find_library(_GMPXX_LIBRARY NAMES gmpxx
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _GMP_INCLUDE_DIR OR NOT _GMP_LIBRARY)
        message(FATAL_ERROR
            "pkg_gmp_declare: GMP not found under ${PKG_PREFIX}\n"
            "  include: ${_GMP_INCLUDE_DIR}\n"
            "  library: ${_GMP_LIBRARY}")
    endif()

    set(_targets "")

    add_library(gmp::gmp UNKNOWN IMPORTED GLOBAL)
    set_target_properties(gmp::gmp PROPERTIES
        IMPORTED_LOCATION "${_GMP_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_GMP_INCLUDE_DIR}")
    list(APPEND _targets gmp::gmp)

    if(_GMPXX_LIBRARY)
        add_library(gmp::gmpxx UNKNOWN IMPORTED GLOBAL)
        set_target_properties(gmp::gmpxx PROPERTIES
            IMPORTED_LOCATION "${_GMPXX_LIBRARY}"
            INTERFACE_INCLUDE_DIRECTORIES "${_GMP_INCLUDE_DIR}")
        set_property(TARGET gmp::gmpxx APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES gmp::gmp)
        list(APPEND _targets gmp::gmpxx)
    endif()

    set(PKG_TARGETS "${_targets}" PARENT_SCOPE)

    _loader_version_from_file("${_GMP_INCLUDE_DIR}/gmp.h"
        "__GNU_MP_VERSION[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_GMP_INCLUDE_DIR}/gmp.h"
        "__GNU_MP_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_GMP_INCLUDE_DIR}/gmp.h"
        "__GNU_MP_VERSION_PATCHLEVEL[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()

    register_package_dlls(
        "${PKG_PREFIX}/bin/libgmp*.dll"
        "${PKG_PREFIX}/bin/gmp*.dll")
    message(STATUS "load_package(gmp): ${_GMP_LIBRARY}")
endfunction()
