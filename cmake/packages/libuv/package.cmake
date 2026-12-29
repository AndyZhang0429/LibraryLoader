# libuv: cross-platform asynchronous I/O (https://github.com/libuv/libuv)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS uv::uv)
set(PKG_VERSION "1.53.0")
set(PKG_LOCATE_HEADER "include/uv.h")
set(PKG_LOCATE_GLOBS "lib*/libuv.*" "lib*/uv.lib" "lib*/uv_a.lib")
set(PKG_CMAKE_ARGS
    -DLIBUV_BUILD_TESTS=OFF
    -DLIBUV_BUILD_BENCH=OFF
    -DBUILD_SHARED_LIBS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/libuv/libuv/archive/refs/tags/v1.53.0.tar.gz")

# Version of an install root; used before the package is declared so that an
# auto-discovered install outside the requested range can be rejected early.
function(pkg_libuv_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/uv/version.h"
        "UV_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/uv/version.h"
        "UV_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/uv/version.h"
        "UV_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_libuv_declare)
    if(TARGET uv::uv)
        return()
    endif()

    find_path(_UV_INCLUDE_DIR uv.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_UV_LIBRARY NAMES uv_a uv
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _UV_INCLUDE_DIR OR NOT _UV_LIBRARY)
        message(FATAL_ERROR
            "pkg_libuv_declare: libuv not found under ${PKG_PREFIX}\n"
            "  include: ${_UV_INCLUDE_DIR}\n"
            "  library: ${_UV_LIBRARY}")
    endif()

    add_library(uv::uv STATIC IMPORTED GLOBAL)
    set_target_properties(uv::uv PROPERTIES
        IMPORTED_LOCATION "${_UV_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_UV_INCLUDE_DIR}")

    # libuv's static library depends on the Windows socket/registry APIs.
    if(WIN32)
        set_target_properties(uv::uv PROPERTIES
            INTERFACE_LINK_LIBRARIES "ws2_32;iphlpapi;userenv;psapi;shell32;advapi32;user32")
    endif()

    _loader_version_from_file("${_UV_INCLUDE_DIR}/uv/version.h"
        "UV_VERSION_MAJOR[ \t]+([0-9]+)" _uv_major)
    _loader_version_from_file("${_UV_INCLUDE_DIR}/uv/version.h"
        "UV_VERSION_MINOR[ \t]+([0-9]+)" _uv_minor)
    _loader_version_from_file("${_UV_INCLUDE_DIR}/uv/version.h"
        "UV_VERSION_PATCH[ \t]+([0-9]+)" _uv_patch)
    if(NOT "${_uv_major}" STREQUAL "" AND
       NOT "${_uv_minor}" STREQUAL "" AND
       NOT "${_uv_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION
            "${_uv_major}.${_uv_minor}.${_uv_patch}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/*uv*.dll")
endfunction()
