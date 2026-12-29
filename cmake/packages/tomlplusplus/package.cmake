# toml++: TOML parser and serializer for C++ (https://github.com/marzer/tomlplusplus)
# Header-only package.

set(PKG_METHOD headers)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_TARGETS tomlplusplus::tomlplusplus)
set(PKG_VERSION "3.4.0")
set(PKG_LOCATE_HEADER "include/toml++/toml.hpp")
set(PKG_HEADERS "include=include")
set(PKG_SOURCE_URLS
    "https://github.com/marzer/tomlplusplus/archive/refs/tags/v3.4.0.tar.gz")

function(_pkg_tomlpp_version_from_include include_dir out)
    set(_version "")
    foreach(_file IN ITEMS
            "${include_dir}/toml++/impl/version.h"
            "${include_dir}/toml++/toml.hpp")
        if(NOT EXISTS "${_file}")
            continue()
        endif()
        _loader_version_from_file("${_file}"
            "TOML_LIB_MAJOR[ \t]+([0-9]+)" _major)
        _loader_version_from_file("${_file}"
            "TOML_LIB_MINOR[ \t]+([0-9]+)" _minor)
        _loader_version_from_file("${_file}"
            "TOML_LIB_PATCH[ \t]+([0-9]+)" _patch)
        if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
           NOT "${_patch}" STREQUAL "")
            set(_version "${_major}.${_minor}.${_patch}")
            break()
        endif()
    endforeach()
    set(${out} "${_version}" PARENT_SCOPE)
endfunction()

function(pkg_tomlplusplus_version root out)
    _pkg_tomlpp_version_from_include("${root}/include" _version)
    set(${out} "${_version}" PARENT_SCOPE)
endfunction()

function(pkg_tomlplusplus_declare)
    if(TARGET tomlplusplus::tomlplusplus)
        return()
    endif()

    find_path(_TOMLPP_INCLUDE_DIR toml++/toml.hpp
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _TOMLPP_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_tomlplusplus_declare: toml++/toml.hpp not found under ${PKG_PREFIX}")
    endif()

    add_library(tomlplusplus::tomlplusplus INTERFACE IMPORTED GLOBAL)
    set_target_properties(tomlplusplus::tomlplusplus PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_TOMLPP_INCLUDE_DIR}")

    _pkg_tomlpp_version_from_include("${_TOMLPP_INCLUDE_DIR}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()
endfunction()
