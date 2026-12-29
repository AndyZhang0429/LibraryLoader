# HarfBuzz: text shaping engine (https://harfbuzz.github.io/)
# Optional backends are disabled so the library builds on its own.

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS harfbuzz::harfbuzz)
set(PKG_VERSION "10.1.0")
set(PKG_LOCATE_HEADER "include/harfbuzz/hb.h")
set(PKG_LOCATE_GLOBS "lib*/libharfbuzz.*" "lib*/harfbuzz.lib")
set(PKG_CMAKE_ARGS
    -DHB_BUILD_UTILS=OFF
    -DHB_BUILD_TESTS=OFF
    -DHB_HAVE_FREETYPE=OFF
    -DHB_HAVE_GLIB=OFF
    -DHB_HAVE_ICU=OFF
    -DHB_HAVE_CAIRO=OFF
    -DBUILD_SHARED_LIBS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/harfbuzz/harfbuzz/releases/download/10.1.0/harfbuzz-10.1.0.tar.xz")

function(pkg_harfbuzz_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/harfbuzz/hb-version.h"
        "HB_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/harfbuzz/hb-version.h"
        "HB_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/harfbuzz/hb-version.h"
        "HB_VERSION_MICRO[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_harfbuzz_declare)
    if(TARGET harfbuzz::harfbuzz)
        return()
    endif()

    find_path(_HB_INCLUDE_DIR harfbuzz/hb.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_HB_LIBRARY NAMES harfbuzz
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _HB_INCLUDE_DIR OR NOT _HB_LIBRARY)
        message(FATAL_ERROR
            "pkg_harfbuzz_declare: HarfBuzz not found under ${PKG_PREFIX}\n"
            "  include: ${_HB_INCLUDE_DIR}\n"
            "  library: ${_HB_LIBRARY}")
    endif()

    add_library(harfbuzz::harfbuzz UNKNOWN IMPORTED GLOBAL)
    set_target_properties(harfbuzz::harfbuzz PROPERTIES
        IMPORTED_LOCATION "${_HB_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_HB_INCLUDE_DIR}")

    _loader_version_from_file("${_HB_INCLUDE_DIR}/harfbuzz/hb-version.h"
        "HB_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_HB_INCLUDE_DIR}/harfbuzz/hb-version.h"
        "HB_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_HB_INCLUDE_DIR}/harfbuzz/hb-version.h"
        "HB_VERSION_MICRO[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/libharfbuzz*.dll")
endfunction()
