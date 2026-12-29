# spdlog: fast C++ logging library (https://github.com/gabime/spdlog)

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS spdlog::spdlog)
set(PKG_VERSION "1.17.0")
set(PKG_LOCATE_HEADER "include/spdlog/spdlog.h")
set(PKG_LOCATE_GLOBS "lib*/libspdlog.*" "lib*/spdlog.lib")
set(PKG_CMAKE_ARGS
    -DSPDLOG_BUILD_EXAMPLE=OFF
    -DSPDLOG_BUILD_TESTS=OFF
    -DSPDLOG_BUILD_BENCH=OFF
    -DSPDLOG_BUILD_SHARED=OFF
    -DSPDLOG_FMT_EXTERNAL=OFF
    -DBUILD_SHARED_LIBS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/gabime/spdlog/archive/refs/tags/v1.17.0.tar.gz")

# Version of an install root; used before the package is declared so that an
# auto-discovered install outside the requested range can be rejected early.
function(pkg_spdlog_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/spdlog/version.h"
        "SPDLOG_VER_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/spdlog/version.h"
        "SPDLOG_VER_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/spdlog/version.h"
        "SPDLOG_VER_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_spdlog_declare)
    if(TARGET spdlog::spdlog)
        return()
    endif()

    find_path(_SPDLOG_INCLUDE_DIR spdlog/spdlog.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_SPDLOG_LIBRARY NAMES spdlog
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _SPDLOG_INCLUDE_DIR OR NOT _SPDLOG_LIBRARY)
        message(FATAL_ERROR
            "pkg_spdlog_declare: spdlog not found under ${PKG_PREFIX}\n"
            "  include: ${_SPDLOG_INCLUDE_DIR}\n"
            "  library: ${_SPDLOG_LIBRARY}")
    endif()

    add_library(spdlog::spdlog STATIC IMPORTED GLOBAL)
    set_target_properties(spdlog::spdlog PROPERTIES
        IMPORTED_LOCATION "${_SPDLOG_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_SPDLOG_INCLUDE_DIR}")

    _loader_version_from_file("${_SPDLOG_INCLUDE_DIR}/spdlog/version.h"
        "SPDLOG_VER_MAJOR[ \t]+([0-9]+)" _spdlog_major)
    _loader_version_from_file("${_SPDLOG_INCLUDE_DIR}/spdlog/version.h"
        "SPDLOG_VER_MINOR[ \t]+([0-9]+)" _spdlog_minor)
    _loader_version_from_file("${_SPDLOG_INCLUDE_DIR}/spdlog/version.h"
        "SPDLOG_VER_PATCH[ \t]+([0-9]+)" _spdlog_patch)

    # Never test a version component with if(<value>): "0" is a false constant.
    if(NOT "${_spdlog_major}" STREQUAL "" AND
       NOT "${_spdlog_minor}" STREQUAL "" AND
       NOT "${_spdlog_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION
            "${_spdlog_major}.${_spdlog_minor}.${_spdlog_patch}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/*spdlog*.dll")
endfunction()
