# c-ares: asynchronous DNS resolver (https://github.com/c-ares/c-ares)
# The package name has no dash so that pkg_<name>_declare() stays a valid
# CMake command name: load_package(cares ...).

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS c-ares::cares)
set(PKG_VERSION "1.34.9")
set(PKG_LOCATE_HEADER "include/ares.h")
set(PKG_LOCATE_GLOBS "lib*/libcares.*" "lib*/cares.lib")
set(PKG_CMAKE_ARGS
    -DCARES_STATIC=ON
    -DCARES_SHARED=OFF
    -DCARES_BUILD_TESTS=OFF
    -DCARES_BUILD_TOOLS=OFF
    -DCARES_INSTALL=ON
    -DBUILD_SHARED_LIBS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/c-ares/c-ares/archive/refs/tags/v1.34.9.tar.gz")

# Version of an install root; used before the package is declared so that an
# auto-discovered install outside the requested range can be rejected early.
function(pkg_cares_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/ares_version.h"
        "ARES_VERSION_STR[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_cares_declare)
    if(TARGET c-ares::cares)
        return()
    endif()

    find_path(_CARES_INCLUDE_DIR ares.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_CARES_LIBRARY NAMES cares
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _CARES_INCLUDE_DIR OR NOT _CARES_LIBRARY)
        message(FATAL_ERROR
            "pkg_cares_declare: c-ares not found under ${PKG_PREFIX}\n"
            "  include: ${_CARES_INCLUDE_DIR}\n"
            "  library: ${_CARES_LIBRARY}")
    endif()

    add_library(c-ares::cares STATIC IMPORTED GLOBAL)
    set_target_properties(c-ares::cares PROPERTIES
        IMPORTED_LOCATION "${_CARES_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_CARES_INCLUDE_DIR}")

    if(WIN32)
        set_target_properties(c-ares::cares PROPERTIES
            INTERFACE_LINK_LIBRARIES "ws2_32")
    endif()

    # A static c-ares on MinGW needs CARES_STATICLIB, otherwise its headers
    # declare the API as dllimport and the symbols do not resolve.
    if(WIN32 AND _CARES_LIBRARY MATCHES "\\.a$" AND NOT _CARES_LIBRARY MATCHES "\\.dll\\.a$")
        set_property(TARGET c-ares::cares APPEND PROPERTY
            INTERFACE_COMPILE_DEFINITIONS "CARES_STATICLIB")
    endif()

    _loader_version_from_file("${_CARES_INCLUDE_DIR}/ares_version.h"
        "ARES_VERSION_STR[ \t]+\"([0-9.]+)\"" _cares_version)
    if(_cares_version)
        set(PKG_RESOLVED_VERSION "${_cares_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/*cares*.dll")
endfunction()
