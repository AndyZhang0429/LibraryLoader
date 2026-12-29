# CLI11: command line parser for C++ (https://github.com/CLIUtils/CLI11)
# Header-only package.

set(PKG_METHOD headers)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_TARGETS CLI11::CLI11)
set(PKG_VERSION "2.4.2")
set(PKG_LOCATE_HEADER "include/CLI/CLI.hpp")
set(PKG_HEADERS "include=include")
set(PKG_SOURCE_URLS
    "https://github.com/CLIUtils/CLI11/archive/refs/tags/v2.4.2.tar.gz")

function(pkg_cli11_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/CLI/Version.hpp"
        "CLI11_VERSION[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_cli11_declare)
    if(TARGET CLI11::CLI11)
        return()
    endif()

    find_path(_CLI11_INCLUDE_DIR CLI/CLI.hpp
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _CLI11_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_cli11_declare: CLI/CLI.hpp not found under ${PKG_PREFIX}")
    endif()

    add_library(CLI11::CLI11 INTERFACE IMPORTED GLOBAL)
    set_target_properties(CLI11::CLI11 PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_CLI11_INCLUDE_DIR}")

    _loader_version_from_file("${_CLI11_INCLUDE_DIR}/CLI/Version.hpp"
        "CLI11_VERSION[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()
endfunction()
