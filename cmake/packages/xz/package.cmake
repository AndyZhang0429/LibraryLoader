# xz / liblzma: LZMA2 and .xz compression (https://tukaani.org/xz/)
# Autotools build; only the library is needed, so the tools and docs are off.

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM make)
set(PKG_VERSION "5.6.3")
set(PKG_LOCATE_HEADER "include/lzma.h")
set(PKG_LOCATE_GLOBS "lib*/liblzma.*" "lib*/lzma.lib")
set(PKG_URLS
    "https://github.com/tukaani-project/xz/releases/download/v5.6.3/xz-5.6.3.tar.gz"
    "https://tukaani.org/xz/xz-5.6.3.tar.gz")

find_program(_XZ_BASH NAMES bash)
if(NOT _XZ_BASH)
    foreach(_candidate
            "D:/msys64/usr/bin/bash.exe"
            "C:/msys64/usr/bin/bash.exe"
            "C:/Program Files/Git/bin/bash.exe")
        if(EXISTS "${_candidate}")
            set(_XZ_BASH "${_candidate}")
            break()
        endif()
    endforeach()
endif()

if(_XZ_BASH)
    set(_xz_configure
        "${CMAKE_COMMAND}" -E env
        "CC=${CMAKE_C_COMPILER}"
        "CXX=${CMAKE_CXX_COMPILER}"
        "MAKEINFO=true"
        "${_XZ_BASH}" "configure"
        "--prefix=${PKG_PREFIX}"
        "--enable-static" "--disable-shared"
        "--disable-xz" "--disable-xzdec" "--disable-lzmadec"
        "--disable-lzmainfo" "--disable-scripts" "--disable-doc")

    if(WIN32 AND CMAKE_C_COMPILER)
        execute_process(
            COMMAND "${CMAKE_C_COMPILER}" -dumpmachine
            OUTPUT_VARIABLE _xz_triplet
            OUTPUT_STRIP_TRAILING_WHITESPACE
            ERROR_QUIET)
        if(_xz_triplet)
            list(APPEND _xz_configure
                "--build=${_xz_triplet}" "--host=${_xz_triplet}")
        endif()
    endif()

    set(PKG_CONFIGURE_COMMAND ${_xz_configure})
endif()

function(pkg_xz_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/lzma/version.h"
        "LZMA_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/lzma/version.h"
        "LZMA_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/lzma/version.h"
        "LZMA_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_xz_declare)
    if(TARGET lzma::lzma)
        return()
    endif()

    find_path(_XZ_INCLUDE_DIR lzma.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_XZ_LIBRARY NAMES lzma liblzma
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _XZ_INCLUDE_DIR OR NOT _XZ_LIBRARY)
        message(FATAL_ERROR
            "pkg_xz_declare: liblzma not found under ${PKG_PREFIX}\n"
            "  include: ${_XZ_INCLUDE_DIR}\n"
            "  library: ${_XZ_LIBRARY}")
    endif()

    add_library(lzma::lzma UNKNOWN IMPORTED GLOBAL)
    set_target_properties(lzma::lzma PROPERTIES
        IMPORTED_LOCATION "${_XZ_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_XZ_INCLUDE_DIR}")

    _loader_version_from_file("${_XZ_INCLUDE_DIR}/lzma/version.h"
        "LZMA_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_XZ_INCLUDE_DIR}/lzma/version.h"
        "LZMA_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_XZ_INCLUDE_DIR}/lzma/version.h"
        "LZMA_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/liblzma*.dll")
endfunction()
