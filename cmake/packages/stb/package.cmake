# stb: single-file public domain libraries (https://github.com/nothings/stb)
#
# Header-only package: every root .h/.c file is installed under include/stb.
# stb has no releases, so the master archive is used; the version is read from
# stb_image.h ("stb_image - v2.30").

set(PKG_METHOD headers)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_TARGETS stb::stb)
set(PKG_VERSION "")
set(PKG_LOCATE_HEADER "include/stb/stb_image.h")
set(PKG_HEADERS "*.h=include/stb" "*.c=include/stb")
set(PKG_SOURCE_URLS
    "https://github.com/nothings/stb/archive/refs/heads/master.tar.gz")

function(pkg_stb_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/stb/stb_image.h"
        "stb_image - v([0-9.]+)" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_stb_declare)
    if(TARGET stb::stb)
        return()
    endif()

    find_path(_STB_INCLUDE_DIR stb/stb_image.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _STB_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_stb_declare: stb/stb_image.h not found under ${PKG_PREFIX}")
    endif()

    add_library(stb::stb INTERFACE IMPORTED GLOBAL)
    set_target_properties(stb::stb PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_STB_INCLUDE_DIR}")

    _loader_version_from_file("${_STB_INCLUDE_DIR}/stb/stb_image.h"
        "stb_image - v([0-9.]+)" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()
endfunction()
