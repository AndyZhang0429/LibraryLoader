# simdjson: parsing gigabytes of JSON per second (https://simdjson.org/)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS simdjson::simdjson)
set(PKG_VERSION "3.10.1")
set(PKG_LOCATE_HEADER "include/simdjson.h")
set(PKG_LOCATE_GLOBS "lib*/libsimdjson.*" "lib*/simdjson.lib")
set(PKG_CMAKE_ARGS
    -DSIMDJSON_DEVELOPER_MODE=OFF
    -DSIMDJSON_BUILD_STATIC=ON
    -DSIMDJSON_BUILD_SHARED=OFF
    -DBUILD_SHARED_LIBS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/simdjson/simdjson/releases/download/v3.10.1/simdjson-3.10.1.tar.gz")

function(pkg_simdjson_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/simdjson/simdjson_version.h"
        "SIMDJSON_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/simdjson/simdjson_version.h"
        "SIMDJSON_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/simdjson/simdjson_version.h"
        "SIMDJSON_VERSION_REVISION[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_simdjson_declare)
    if(TARGET simdjson::simdjson)
        return()
    endif()

    find_path(_SIMDJSON_INCLUDE_DIR simdjson.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_SIMDJSON_LIBRARY NAMES simdjson
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _SIMDJSON_INCLUDE_DIR OR NOT _SIMDJSON_LIBRARY)
        message(FATAL_ERROR
            "pkg_simdjson_declare: simdjson not found under ${PKG_PREFIX}\n"
            "  include: ${_SIMDJSON_INCLUDE_DIR}\n"
            "  library: ${_SIMDJSON_LIBRARY}")
    endif()

    add_library(simdjson::simdjson UNKNOWN IMPORTED GLOBAL)
    set_target_properties(simdjson::simdjson PROPERTIES
        IMPORTED_LOCATION "${_SIMDJSON_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_SIMDJSON_INCLUDE_DIR}")

    _loader_version_from_file("${_SIMDJSON_INCLUDE_DIR}/simdjson/simdjson_version.h"
        "SIMDJSON_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_SIMDJSON_INCLUDE_DIR}/simdjson/simdjson_version.h"
        "SIMDJSON_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_SIMDJSON_INCLUDE_DIR}/simdjson/simdjson_version.h"
        "SIMDJSON_VERSION_REVISION[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/simdjson*.dll")
endfunction()
