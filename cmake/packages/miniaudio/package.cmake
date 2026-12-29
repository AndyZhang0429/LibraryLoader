# miniaudio: single-header audio playback and capture
# (https://github.com/mackron/miniaudio)
# Header-only package: define MINIAUDIO_IMPLEMENTATION in one source file.

set(PKG_METHOD headers)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_TARGETS miniaudio::miniaudio)
set(PKG_VERSION "")
set(PKG_LOCATE_HEADER "include/miniaudio.h")
set(PKG_HEADERS "miniaudio.h")
set(PKG_SOURCE_URLS
    "https://github.com/mackron/miniaudio/archive/refs/heads/master.tar.gz")

function(pkg_miniaudio_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/miniaudio.h"
        "MA_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/miniaudio.h"
        "MA_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/miniaudio.h"
        "MA_VERSION_REVISION[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_miniaudio_declare)
    if(TARGET miniaudio::miniaudio)
        return()
    endif()

    find_path(_MINIAUDIO_INCLUDE_DIR miniaudio.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _MINIAUDIO_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_miniaudio_declare: miniaudio.h not found under ${PKG_PREFIX}")
    endif()

    add_library(miniaudio::miniaudio INTERFACE IMPORTED GLOBAL)
    set_target_properties(miniaudio::miniaudio PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_MINIAUDIO_INCLUDE_DIR}")

    pkg_miniaudio_version("${PKG_PREFIX}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()
endfunction()
