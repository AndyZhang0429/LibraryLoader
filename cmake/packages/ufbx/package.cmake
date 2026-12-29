# ufbx: single-file FBX loader (https://github.com/ufbx/ufbx)
# Upstream ships ufbx.h + ufbx.c without a build system, so the loader
# precompiles ufbx.c into a static library in the package cache.

set(PKG_BUILD_SYSTEM cmake)
set(PKG_CMAKE_TEMPLATE "${CMAKE_CURRENT_LIST_DIR}/CMakeLists.in")
set(PKG_TARGETS ufbx::ufbx)
set(PKG_VERSION "0.18.0")
set(PKG_LOCATE_HEADER "include/ufbx.h")
set(PKG_LOCATE_GLOBS "lib*/libufbx.*" "lib*/ufbx.lib")
set(PKG_SOURCE_URLS
    "https://github.com/ufbx/ufbx/archive/refs/tags/v0.18.0.tar.gz"
    "https://github.com/ufbx/ufbx/archive/refs/heads/master.tar.gz")

function(pkg_ufbx_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/ufbx.h"
        "UFBX_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/ufbx.h"
        "UFBX_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "")
        set(${out} "${_major}.${_minor}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_ufbx_declare)
    if(TARGET ufbx::ufbx)
        return()
    endif()

    find_path(_UFBX_INCLUDE_DIR ufbx.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_UFBX_LIBRARY NAMES ufbx
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _UFBX_INCLUDE_DIR OR NOT _UFBX_LIBRARY)
        message(FATAL_ERROR
            "pkg_ufbx_declare: ufbx not found under ${PKG_PREFIX}\n"
            "  include: ${_UFBX_INCLUDE_DIR}\n"
            "  library: ${_UFBX_LIBRARY}")
    endif()

    add_library(ufbx::ufbx STATIC IMPORTED GLOBAL)
    set_target_properties(ufbx::ufbx PROPERTIES
        IMPORTED_LOCATION "${_UFBX_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_UFBX_INCLUDE_DIR}")

    _loader_version_from_file("${_UFBX_INCLUDE_DIR}/ufbx.h"
        "UFBX_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_UFBX_INCLUDE_DIR}/ufbx.h"
        "UFBX_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}" PARENT_SCOPE)
    endif()

    message(STATUS "load_package(ufbx): ${_UFBX_LIBRARY}")
endfunction()
