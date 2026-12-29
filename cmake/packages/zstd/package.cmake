# zstd: Accept-Encoding: zstd decompression

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_FIND_VARS ZSTD_ROOT)
set(PKG_TARGETS zstd::libzstd)
set(PKG_VERSION "1.5.6")
set(PKG_SOURCE_SUBDIR "build/cmake")
set(PKG_LOCATE_HEADER "include/zstd.h")
set(PKG_LOCATE_GLOBS "lib*/libzstd.*" "lib*/zstd.lib")
set(PKG_CMAKE_ARGS
    -DZSTD_BUILD_PROGRAMS=OFF
    -DZSTD_BUILD_TESTS=OFF
    -DZSTD_BUILD_SHARED=OFF
    -DZSTD_BUILD_STATIC=ON
    -DZSTD_LEGACY_SUPPORT=OFF
    -DZSTD_MULTITHREAD_SUPPORT=OFF)

set(PKG_SOURCE_URLS
    "https://github.com/facebook/zstd/releases/download/v1.5.6/zstd-1.5.6.tar.gz")

# Version of an install root; used before the package is declared so that an
# auto-discovered install outside the requested range can be rejected early.
function(pkg_zstd_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/zstd.h"
        "ZSTD_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/zstd.h"
        "ZSTD_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/zstd.h"
        "ZSTD_VERSION_RELEASE[ \t]+([0-9]+)" _release)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_release}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_release}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_zstd_declare)
    if(TARGET zstd::libzstd)
        return()
    endif()

    find_path(_ZSTD_INCLUDE_DIR zstd.h
        HINTS "${PKG_PREFIX}" "${ZSTD_ROOT}"
        PATH_SUFFIXES include)
    find_library(_ZSTD_LIB NAMES zstd libzstd_static zstd_static
        HINTS "${PKG_PREFIX}" "${ZSTD_ROOT}"
        PATH_SUFFIXES lib)

    if(NOT _ZSTD_INCLUDE_DIR OR NOT _ZSTD_LIB)
        message(FATAL_ERROR
            "pkg_zstd_declare: zstd not found\n"
            "  include: ${_ZSTD_INCLUDE_DIR}\n"
            "  lib: ${_ZSTD_LIB}")
    endif()

    add_library(zstd::libzstd STATIC IMPORTED GLOBAL)
    set_target_properties(zstd::libzstd PROPERTIES
        IMPORTED_LOCATION "${_ZSTD_LIB}"
        INTERFACE_INCLUDE_DIRECTORIES "${_ZSTD_INCLUDE_DIR}")

    # A local install may provide an import library (MSYS2 ships libzstd.dll.a
    # plus bin/libzstd.dll), in which case the DLL has to be deployed next to the
    # executable; a static install simply matches no file here.
    register_package_dlls("${PKG_PREFIX}/bin/*zstd*.dll")

    _loader_version_from_file("${_ZSTD_INCLUDE_DIR}/zstd.h" "ZSTD_VERSION_MAJOR[ \t]+([0-9]+)" _zstd_major)
    _loader_version_from_file("${_ZSTD_INCLUDE_DIR}/zstd.h" "ZSTD_VERSION_MINOR[ \t]+([0-9]+)" _zstd_minor)
    _loader_version_from_file("${_ZSTD_INCLUDE_DIR}/zstd.h" "ZSTD_VERSION_RELEASE[ \t]+([0-9]+)" _zstd_release)
    if(_zstd_major AND _zstd_minor AND _zstd_release)
        set(PKG_RESOLVED_VERSION "${_zstd_major}.${_zstd_minor}.${_zstd_release}" PARENT_SCOPE)
    endif()

    message(STATUS "load_package(zstd): ${_ZSTD_LIB}")
endfunction()
