# FLAC: lossless audio codec (https://xiph.org/flac/)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS flac::flac)
set(PKG_VERSION "1.4.3")
set(PKG_LOCATE_HEADER "include/FLAC/stream_decoder.h")
set(PKG_LOCATE_GLOBS "lib*/libFLAC.*" "lib*/FLAC.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DBUILD_PROGRAMS=OFF
    -DBUILD_EXAMPLES=OFF
    -DBUILD_TESTING=OFF
    -DBUILD_DOCS=OFF
    -DWITH_OGG=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/xiph/flac/releases/download/1.4.3/flac-1.4.3.tar.xz"
    "https://downloads.xiph.org/releases/flac/flac-1.4.3.tar.xz")

function(pkg_flac_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/FLAC/format.h"
        "FLAC__VERSION_STRING[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_flac_declare)
    if(TARGET flac::flac)
        return()
    endif()

    find_path(_FLAC_INCLUDE_DIR FLAC/stream_decoder.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_FLAC_LIBRARY NAMES FLAC flac
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _FLAC_INCLUDE_DIR OR NOT _FLAC_LIBRARY)
        message(FATAL_ERROR
            "pkg_flac_declare: FLAC not found under ${PKG_PREFIX}\n"
            "  include: ${_FLAC_INCLUDE_DIR}\n"
            "  library: ${_FLAC_LIBRARY}")
    endif()

    add_library(flac::flac UNKNOWN IMPORTED GLOBAL)
    set_target_properties(flac::flac PROPERTIES
        IMPORTED_LOCATION "${_FLAC_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_FLAC_INCLUDE_DIR}")

    pkg_flac_version("${PKG_PREFIX}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/libFLAC*.dll")
endfunction()
