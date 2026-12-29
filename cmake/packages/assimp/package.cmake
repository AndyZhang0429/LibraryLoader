# Assimp: Open Asset Import Library (https://github.com/assimp/assimp)
# Full CMake build into the package cache; all importers are enabled by default
# (that is what makes the configure/build slow).

set(PKG_DOWNLOAD_TIMEOUT 1800)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS assimp::assimp)
set(PKG_VERSION "5.4.3")
set(PKG_LOCATE_HEADER "include/assimp/scene.h")
set(PKG_LOCATE_GLOBS "lib*/libassimp.*" "lib*/assimp.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DASSIMP_BUILD_TESTS=OFF
    -DASSIMP_BUILD_ASSIMP_TOOLS=OFF
    -DASSIMP_BUILD_SAMPLES=OFF
    -DASSIMP_BUILD_ZLIB=ON
    -DASSIMP_WARNINGS_AS_ERRORS=OFF
    -DASSIMP_INSTALL=ON)
set(PKG_SOURCE_URLS
    "https://github.com/assimp/assimp/archive/refs/tags/v5.4.3.tar.gz")

function(pkg_assimp_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/assimp/revision.h"
        "ASSIMP_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/assimp/revision.h"
        "ASSIMP_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/assimp/revision.h"
        "ASSIMP_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_assimp_declare)
    if(TARGET assimp::assimp)
        return()
    endif()

    find_path(_ASSIMP_INCLUDE_DIR assimp/scene.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_ASSIMP_LIBRARY NAMES assimp
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _ASSIMP_INCLUDE_DIR OR NOT _ASSIMP_LIBRARY)
        message(FATAL_ERROR
            "pkg_assimp_declare: assimp not found under ${PKG_PREFIX}\n"
            "  include: ${_ASSIMP_INCLUDE_DIR}\n"
            "  library: ${_ASSIMP_LIBRARY}")
    endif()

    add_library(assimp::assimp UNKNOWN IMPORTED GLOBAL)
    set_target_properties(assimp::assimp PROPERTIES
        IMPORTED_LOCATION "${_ASSIMP_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_ASSIMP_INCLUDE_DIR}")

    pkg_assimp_version("${PKG_PREFIX}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/assimp*.dll")
endfunction()
