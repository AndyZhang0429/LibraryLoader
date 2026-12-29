# nlohmann_json: JSON for Modern C++ (https://github.com/nlohmann/json)
# Header-only: the build only installs the headers.

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS nlohmann_json::nlohmann_json)
set(PKG_VERSION "3.12.0")
set(PKG_LOCATE_HEADER "include/nlohmann/json.hpp")
set(PKG_CMAKE_ARGS
    -DJSON_BuildTests=OFF
    -DJSON_Install=ON)
set(PKG_SOURCE_URLS
    "https://github.com/nlohmann/json/archive/refs/tags/v3.12.0.tar.gz")

# The version macros moved from json.hpp to detail/abi_macros.hpp in 3.11.
function(_pkg_json_version_from_include include_dir out)
    set(_file "${include_dir}/nlohmann/detail/abi_macros.hpp")
    if(NOT EXISTS "${_file}")
        set(_file "${include_dir}/nlohmann/json.hpp")
    endif()

    _loader_version_from_file("${_file}"
        "NLOHMANN_JSON_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_file}"
        "NLOHMANN_JSON_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_file}"
        "NLOHMANN_JSON_VERSION_PATCH[ \t]+([0-9]+)" _patch)

    set(_version "")
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(_version "${_major}.${_minor}.${_patch}")
    endif()
    set(${out} "${_version}" PARENT_SCOPE)
endfunction()

# Version of an install root; used before the package is declared so that an
# auto-discovered install outside the requested range can be rejected early.
function(pkg_nlohmann_json_version root out)
    _pkg_json_version_from_include("${root}/include" _version)
    set(${out} "${_version}" PARENT_SCOPE)
endfunction()

function(pkg_nlohmann_json_declare)
    if(TARGET nlohmann_json::nlohmann_json)
        return()
    endif()

    find_path(_JSON_INCLUDE_DIR nlohmann/json.hpp
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _JSON_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_nlohmann_json_declare: nlohmann/json.hpp not found under ${PKG_PREFIX}\n"
            "  include: ${_JSON_INCLUDE_DIR}")
    endif()

    add_library(nlohmann_json::nlohmann_json INTERFACE IMPORTED GLOBAL)
    set_target_properties(nlohmann_json::nlohmann_json PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_JSON_INCLUDE_DIR}")

    _pkg_json_version_from_include("${_JSON_INCLUDE_DIR}" _json_version)
    if(_json_version)
        set(PKG_RESOLVED_VERSION "${_json_version}" PARENT_SCOPE)
    endif()
endfunction()
