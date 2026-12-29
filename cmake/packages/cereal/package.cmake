# cereal: C++11 serialization library (https://uscilab.github.io/cereal/)
# Header-only package.

set(PKG_METHOD headers)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_TARGETS cereal::cereal)
set(PKG_VERSION "1.3.2")
set(PKG_LOCATE_HEADER "include/cereal/cereal.hpp")
set(PKG_HEADERS "include=include")
set(PKG_SOURCE_URLS
    "https://github.com/USCiLab/cereal/archive/refs/tags/v1.3.2.tar.gz")

function(pkg_cereal_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/cereal/version.hpp"
        "CEREAL_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/cereal/version.hpp"
        "CEREAL_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/cereal/version.hpp"
        "CEREAL_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_cereal_declare)
    if(TARGET cereal::cereal)
        return()
    endif()

    find_path(_CEREAL_INCLUDE_DIR cereal/cereal.hpp
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _CEREAL_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_cereal_declare: cereal/cereal.hpp not found under ${PKG_PREFIX}")
    endif()

    add_library(cereal::cereal INTERFACE IMPORTED GLOBAL)
    set_target_properties(cereal::cereal PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_CEREAL_INCLUDE_DIR}")

    pkg_cereal_version("${PKG_PREFIX}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()
endfunction()
