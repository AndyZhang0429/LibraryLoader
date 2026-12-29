# Catch2 v2: single-header testing framework (https://github.com/catchorg/Catch2)
# Header-only package: Catch2 v2 ships a single include that needs no build.

set(PKG_METHOD headers)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_TARGETS Catch2::Catch2)
set(PKG_VERSION "2.13.10")
set(PKG_LOCATE_HEADER "include/catch2/catch.hpp")
set(PKG_HEADERS "single_include/catch2=include/catch2")
set(PKG_SOURCE_URLS
    "https://github.com/catchorg/Catch2/archive/refs/tags/v2.13.10.tar.gz")

function(pkg_catch2_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/catch2/catch.hpp"
        "CATCH_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/catch2/catch.hpp"
        "CATCH_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/catch2/catch.hpp"
        "CATCH_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_catch2_declare)
    if(TARGET Catch2::Catch2)
        return()
    endif()

    find_path(_CATCH2_INCLUDE_DIR catch2/catch.hpp
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _CATCH2_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_catch2_declare: catch2/catch.hpp not found under ${PKG_PREFIX}")
    endif()

    add_library(Catch2::Catch2 INTERFACE IMPORTED GLOBAL)
    set_target_properties(Catch2::Catch2 PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_CATCH2_INCLUDE_DIR}")

    _loader_version_from_file("${_CATCH2_INCLUDE_DIR}/catch2/catch.hpp"
        "CATCH_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_CATCH2_INCLUDE_DIR}/catch2/catch.hpp"
        "CATCH_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_CATCH2_INCLUDE_DIR}/catch2/catch.hpp"
        "CATCH_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()
