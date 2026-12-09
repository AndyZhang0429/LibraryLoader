# MPC: arbitrary precision complex numbers (https://www.multiprecision.org/mpc/)
# Autotools build on top of MPFR and GMP.

set(PKG_DEPENDS mpfr)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM make)
set(PKG_VERSION "1.3.1")
set(PKG_LOCATE_HEADER "include/mpc.h")
set(PKG_LOCATE_GLOBS "lib*/libmpc.*" "lib*/mpc.lib")
set(PKG_URLS
    "https://ftp.gnu.org/gnu/mpc/mpc-1.3.1.tar.gz"
    "https://www.multiprecision.org/downloads/mpc-1.3.1.tar.gz")

find_program(_MPC_BASH NAMES bash)
if(NOT _MPC_BASH)
    foreach(_candidate
            "D:/msys64/usr/bin/bash.exe"
            "C:/msys64/usr/bin/bash.exe"
            "C:/Program Files/Git/bin/bash.exe")
        if(EXISTS "${_candidate}")
            set(_MPC_BASH "${_candidate}")
            break()
        endif()
    endforeach()
endif()

if(_MPC_BASH)
    set(_mpc_configure
        "${CMAKE_COMMAND}" -E env
        "CC=${CMAKE_C_COMPILER}"
        "CXX=${CMAKE_CXX_COMPILER}"
        "MAKEINFO=true"
        "${_MPC_BASH}" "configure"
        "--prefix=${PKG_PREFIX}"
        "--enable-static" "--disable-shared")

    get_property(_mpc_mpfr GLOBAL PROPERTY LOADER_PACKAGE_PREFIX_mpfr)
    if(_mpc_mpfr)
        list(APPEND _mpc_configure
            "--with-mpfr-include=${_mpc_mpfr}/include"
            "--with-mpfr-lib=${_mpc_mpfr}/lib")
    endif()
    get_property(_mpc_gmp GLOBAL PROPERTY LOADER_PACKAGE_PREFIX_gmp)
    if(_mpc_gmp)
        list(APPEND _mpc_configure
            "--with-gmp-include=${_mpc_gmp}/include"
            "--with-gmp-lib=${_mpc_gmp}/lib")
    endif()

    if(WIN32 AND CMAKE_C_COMPILER)
        execute_process(
            COMMAND "${CMAKE_C_COMPILER}" -dumpmachine
            OUTPUT_VARIABLE _mpc_triplet
            OUTPUT_STRIP_TRAILING_WHITESPACE
            ERROR_QUIET)
        if(_mpc_triplet)
            list(APPEND _mpc_configure
                "--build=${_mpc_triplet}" "--host=${_mpc_triplet}")
        endif()
    endif()

    set(PKG_CONFIGURE_COMMAND ${_mpc_configure})
endif()

function(pkg_mpc_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/mpc.h"
        "MPC_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/mpc.h"
        "MPC_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "")
        set(${out} "${_major}.${_minor}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_mpc_declare)
    if(TARGET mpc::mpc)
        return()
    endif()

    find_path(_MPC_INCLUDE_DIR mpc.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_MPC_LIBRARY NAMES mpc
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _MPC_INCLUDE_DIR OR NOT _MPC_LIBRARY)
        message(FATAL_ERROR
            "pkg_mpc_declare: MPC not found under ${PKG_PREFIX}\n"
            "  include: ${_MPC_INCLUDE_DIR}\n"
            "  library: ${_MPC_LIBRARY}")
    endif()

    add_library(mpc::mpc UNKNOWN IMPORTED GLOBAL)
    set_target_properties(mpc::mpc PROPERTIES
        IMPORTED_LOCATION "${_MPC_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_MPC_INCLUDE_DIR}")

    if(TARGET mpfr::mpfr)
        set_property(TARGET mpc::mpc APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES mpfr::mpfr)
    endif()

    _loader_version_from_file("${_MPC_INCLUDE_DIR}/mpc.h"
        "MPC_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_MPC_INCLUDE_DIR}/mpc.h"
        "MPC_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/libmpc*.dll")
endfunction()
