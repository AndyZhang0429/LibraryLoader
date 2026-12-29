# EnTT: entity component system (https://github.com/skypjack/entt)
# Header-only package.

set(PKG_METHOD headers)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_TARGETS entt::entt)
set(PKG_VERSION "3.15.0")
set(PKG_LOCATE_HEADER "include/entt/entt.hpp")
set(PKG_HEADERS "src=include")
set(PKG_SOURCE_URLS
    "https://github.com/skypjack/entt/archive/refs/tags/v3.15.0.tar.gz")

function(pkg_entt_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/entt/config/version.hpp"
        "ENTT_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/entt/config/version.hpp"
        "ENTT_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/entt/config/version.hpp"
        "ENTT_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_entt_declare)
    if(TARGET entt::entt)
        return()
    endif()

    find_path(_ENTT_INCLUDE_DIR entt/entt.hpp
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _ENTT_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_entt_declare: entt/entt.hpp not found under ${PKG_PREFIX}")
    endif()

    add_library(entt::entt INTERFACE IMPORTED GLOBAL)
    set_target_properties(entt::entt PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_ENTT_INCLUDE_DIR}")

    pkg_entt_version("${PKG_PREFIX}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()
endfunction()
