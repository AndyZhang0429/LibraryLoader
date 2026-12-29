# sol2: C++ bindings for Lua (https://github.com/ThePhD/sol2)
# Header-only package.

set(PKG_METHOD headers)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_TARGETS sol2::sol2)
set(PKG_VERSION "")
set(PKG_LOCATE_HEADER "include/sol/sol.hpp")
set(PKG_HEADERS "include=include")
set(PKG_SOURCE_URLS
    "https://github.com/ThePhD/sol2/archive/refs/heads/develop.tar.gz")

function(pkg_sol2_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/sol/version.hpp"
        "SOL_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/sol/version.hpp"
        "SOL_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/sol/version.hpp"
        "SOL_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_sol2_declare)
    if(TARGET sol2::sol2)
        return()
    endif()

    find_path(_SOL2_INCLUDE_DIR sol/sol.hpp
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _SOL2_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_sol2_declare: sol/sol.hpp not found under ${PKG_PREFIX}")
    endif()

    add_library(sol2::sol2 INTERFACE IMPORTED GLOBAL)
    set_target_properties(sol2::sol2 PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_SOL2_INCLUDE_DIR}")

    pkg_sol2_version("${PKG_PREFIX}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()
endfunction()
