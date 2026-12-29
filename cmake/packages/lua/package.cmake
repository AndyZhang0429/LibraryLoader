# Lua: embeddable scripting language (https://www.lua.org/)
# Upstream ships a Makefile only, so the loader compiles the interpreter library
# through a recipe-provided CMakeLists template.

set(PKG_BUILD_SYSTEM cmake)
set(PKG_CMAKE_TEMPLATE "${CMAKE_CURRENT_LIST_DIR}/CMakeLists.in")
set(PKG_TARGETS lua::lua)
set(PKG_VERSION "5.4.7")
set(PKG_LOCATE_HEADER "include/lua.h")
set(PKG_LOCATE_GLOBS "lib*/liblua.*" "lib*/lua.lib")
set(PKG_SOURCE_URLS
    "https://www.lua.org/ftp/lua-5.4.7.tar.gz")

function(pkg_lua_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/lua.h"
        "LUA_VERSION_MAJOR[ \t]+\"([0-9]+)\"" _major)
    _loader_version_from_file("${root}/include/lua.h"
        "LUA_VERSION_MINOR[ \t]+\"([0-9]+)\"" _minor)
    _loader_version_from_file("${root}/include/lua.h"
        "LUA_VERSION_RELEASE[ \t]+\"([0-9]+)\"" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_lua_declare)
    if(TARGET lua::lua)
        return()
    endif()

    find_path(_LUA_INCLUDE_DIR lua.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_LUA_LIBRARY NAMES lua liblua
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _LUA_INCLUDE_DIR OR NOT _LUA_LIBRARY)
        message(FATAL_ERROR
            "pkg_lua_declare: Lua not found under ${PKG_PREFIX}\n"
            "  include: ${_LUA_INCLUDE_DIR}\n"
            "  library: ${_LUA_LIBRARY}")
    endif()

    add_library(lua::lua UNKNOWN IMPORTED GLOBAL)
    set_target_properties(lua::lua PROPERTIES
        IMPORTED_LOCATION "${_LUA_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_LUA_INCLUDE_DIR}")

    pkg_lua_version("${PKG_PREFIX}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/lua*.dll")
endfunction()
