# lz4: extremely fast compression (https://github.com/lz4/lz4)
#
# The source layout changed in v1.9.3: the CMake project moved from
# contrib/cmake_unofficial to build/cmake. LZ4_SOURCE_VERSION is the single place
# that decides both the download URL and the build directory.

if(NOT DEFINED LZ4_SOURCE_VERSION)
    set(LZ4_SOURCE_VERSION "1.11.1" CACHE STRING "lz4 version to download and build")
endif()
set(PKG_VERSION "${LZ4_SOURCE_VERSION}")

if(LZ4_SOURCE_VERSION VERSION_LESS "1.9.3")
    set(PKG_SOURCE_SUBDIR "contrib/cmake_unofficial")
else()
    set(PKG_SOURCE_SUBDIR "build/cmake")
endif()

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS lz4::lz4)
set(PKG_LOCATE_HEADER "include/lz4.h")
set(PKG_LOCATE_GLOBS "lib*/liblz4.*" "lib*/lz4.lib")
set(PKG_CMAKE_ARGS
    -DLZ4_BUILD_CLI=OFF
    -DLZ4_BUILD_LEGACY_LZ4C=OFF
    -DBUILD_SHARED_LIBS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/lz4/lz4/archive/refs/tags/v${LZ4_SOURCE_VERSION}.tar.gz")

# Version of an install root; used before the package is declared so that an
# auto-discovered install outside the requested range can be rejected early.
function(pkg_lz4_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/lz4.h"
        "LZ4_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/lz4.h"
        "LZ4_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/lz4.h"
        "LZ4_VERSION_RELEASE[ \t]+([0-9]+)" _release)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_release}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_release}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_lz4_declare)
    if(TARGET lz4::lz4)
        return()
    endif()

    find_path(_LZ4_INCLUDE_DIR lz4.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_LZ4_LIBRARY NAMES lz4
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _LZ4_INCLUDE_DIR OR NOT _LZ4_LIBRARY)
        message(FATAL_ERROR
            "pkg_lz4_declare: lz4 not found under ${PKG_PREFIX}\n"
            "  include: ${_LZ4_INCLUDE_DIR}\n"
            "  library: ${_LZ4_LIBRARY}")
    endif()

    add_library(lz4::lz4 STATIC IMPORTED GLOBAL)
    set_target_properties(lz4::lz4 PROPERTIES
        IMPORTED_LOCATION "${_LZ4_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_LZ4_INCLUDE_DIR}")

    _loader_version_from_file("${_LZ4_INCLUDE_DIR}/lz4.h"
        "LZ4_VERSION_MAJOR[ \t]+([0-9]+)" _lz4_major)
    _loader_version_from_file("${_LZ4_INCLUDE_DIR}/lz4.h"
        "LZ4_VERSION_MINOR[ \t]+([0-9]+)" _lz4_minor)
    _loader_version_from_file("${_LZ4_INCLUDE_DIR}/lz4.h"
        "LZ4_VERSION_RELEASE[ \t]+([0-9]+)" _lz4_release)

    if(NOT "${_lz4_major}" STREQUAL "" AND
       NOT "${_lz4_minor}" STREQUAL "" AND
       NOT "${_lz4_release}" STREQUAL "")
        set(PKG_RESOLVED_VERSION
            "${_lz4_major}.${_lz4_minor}.${_lz4_release}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/*lz4*.dll")
endfunction()
