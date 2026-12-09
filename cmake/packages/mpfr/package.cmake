# MPFR: arbitrary precision floating point (https://www.mpfr.org/)
# Autotools build on top of GMP: the GMP install prefix is passed to configure.

set(PKG_DEPENDS gmp)
set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM make)
set(PKG_VERSION "4.2.1")
set(PKG_LOCATE_HEADER "include/mpfr.h")
set(PKG_LOCATE_GLOBS "lib*/libmpfr.*" "lib*/mpfr.lib")
set(PKG_URLS
    "https://ftp.gnu.org/gnu/mpfr/mpfr-4.2.1.tar.xz"
    "https://www.mpfr.org/mpfr-current/mpfr-4.2.1.tar.xz")

find_program(_MPFR_BASH NAMES bash)
if(NOT _MPFR_BASH)
    foreach(_candidate
            "D:/msys64/usr/bin/bash.exe"
            "C:/msys64/usr/bin/bash.exe"
            "C:/Program Files/Git/bin/bash.exe")
        if(EXISTS "${_candidate}")
            set(_MPFR_BASH "${_candidate}")
            break()
        endif()
    endforeach()
endif()

if(_MPFR_BASH)
    set(_mpfr_configure
        "${CMAKE_COMMAND}" -E env
        "CC=${CMAKE_C_COMPILER}"
        "CXX=${CMAKE_CXX_COMPILER}"
        "MAKEINFO=true"
        "${_MPFR_BASH}" "configure"
        "--prefix=${PKG_PREFIX}"
        "--enable-static" "--disable-shared")

    get_property(_mpfr_gmp GLOBAL PROPERTY LOADER_PACKAGE_PREFIX_gmp)
    if(_mpfr_gmp)
        list(APPEND _mpfr_configure
            "--with-gmp-include=${_mpfr_gmp}/include"
            "--with-gmp-lib=${_mpfr_gmp}/lib")
    endif()

    if(WIN32 AND CMAKE_C_COMPILER)
        execute_process(
            COMMAND "${CMAKE_C_COMPILER}" -dumpmachine
            OUTPUT_VARIABLE _mpfr_triplet
            OUTPUT_STRIP_TRAILING_WHITESPACE
            ERROR_QUIET)
        if(_mpfr_triplet)
            list(APPEND _mpfr_configure
                "--build=${_mpfr_triplet}" "--host=${_mpfr_triplet}")
        endif()
    endif()

    set(PKG_CONFIGURE_COMMAND ${_mpfr_configure})
endif()

function(pkg_mpfr_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/mpfr.h"
        "MPFR_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/mpfr.h"
        "MPFR_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/mpfr.h"
        "MPFR_VERSION_PATCHLEVEL[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_mpfr_declare)
    if(TARGET mpfr::mpfr)
        return()
    endif()

    find_path(_MPFR_INCLUDE_DIR mpfr.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_MPFR_LIBRARY NAMES mpfr
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _MPFR_INCLUDE_DIR OR NOT _MPFR_LIBRARY)
        message(FATAL_ERROR
            "pkg_mpfr_declare: MPFR not found under ${PKG_PREFIX}\n"
            "  include: ${_MPFR_INCLUDE_DIR}\n"
            "  library: ${_MPFR_LIBRARY}")
    endif()

    add_library(mpfr::mpfr UNKNOWN IMPORTED GLOBAL)
    set_target_properties(mpfr::mpfr PROPERTIES
        IMPORTED_LOCATION "${_MPFR_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_MPFR_INCLUDE_DIR}")

    if(TARGET gmp::gmp)
        set_property(TARGET mpfr::mpfr APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES gmp::gmp)
    endif()

    _loader_version_from_file("${_MPFR_INCLUDE_DIR}/mpfr.h"
        "MPFR_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_MPFR_INCLUDE_DIR}/mpfr.h"
        "MPFR_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_MPFR_INCLUDE_DIR}/mpfr.h"
        "MPFR_VERSION_PATCHLEVEL[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/libmpfr*.dll")
endfunction()
