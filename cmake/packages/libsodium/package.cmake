# libsodium: modern, easy-to-use crypto library (https://libsodium.org/)
# Autotools build; the configure script is run with bash like the other
# makefile-based packages.

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM make)
set(PKG_VERSION "1.0.20")
set(PKG_LOCATE_HEADER "include/sodium.h")
set(PKG_LOCATE_GLOBS "lib*/libsodium.*" "lib*/sodium.lib")
set(PKG_URLS
    "https://github.com/jedisct1/libsodium/releases/download/1.0.20-RELEASE/libsodium-1.0.20.tar.gz"
    "https://download.libsodium.org/libsodium/releases/libsodium-1.0.20.tar.gz")

find_program(_SODIUM_BASH NAMES bash)
if(NOT _SODIUM_BASH)
    foreach(_candidate
            "D:/msys64/usr/bin/bash.exe"
            "C:/msys64/usr/bin/bash.exe"
            "C:/Program Files/Git/bin/bash.exe")
        if(EXISTS "${_candidate}")
            set(_SODIUM_BASH "${_candidate}")
            break()
        endif()
    endforeach()
endif()

if(_SODIUM_BASH)
    set(_sodium_configure
        "${CMAKE_COMMAND}" -E env
        "CC=${CMAKE_C_COMPILER}"
        "CXX=${CMAKE_CXX_COMPILER}"
        "${_SODIUM_BASH}" "configure"
        "--prefix=${PKG_PREFIX}"
        "--enable-static" "--disable-shared")

    if(WIN32 AND CMAKE_C_COMPILER)
        execute_process(
            COMMAND "${CMAKE_C_COMPILER}" -dumpmachine
            OUTPUT_VARIABLE _sodium_triplet
            OUTPUT_STRIP_TRAILING_WHITESPACE
            ERROR_QUIET)
        if(_sodium_triplet)
            list(APPEND _sodium_configure
                "--build=${_sodium_triplet}" "--host=${_sodium_triplet}")
        endif()
    endif()

    set(PKG_CONFIGURE_COMMAND ${_sodium_configure})
endif()

function(pkg_libsodium_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/sodium/version.h"
        "SODIUM_VERSION_STRING[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_libsodium_declare)
    if(TARGET sodium::sodium)
        return()
    endif()

    find_path(_SODIUM_INCLUDE_DIR sodium.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_SODIUM_LIBRARY NAMES sodium libsodium
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _SODIUM_INCLUDE_DIR OR NOT _SODIUM_LIBRARY)
        message(FATAL_ERROR
            "pkg_libsodium_declare: libsodium not found under ${PKG_PREFIX}\n"
            "  include: ${_SODIUM_INCLUDE_DIR}\n"
            "  library: ${_SODIUM_LIBRARY}")
    endif()

    add_library(sodium::sodium UNKNOWN IMPORTED GLOBAL)
    set_target_properties(sodium::sodium PROPERTIES
        IMPORTED_LOCATION "${_SODIUM_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_SODIUM_INCLUDE_DIR}")

    if(WIN32)
        set_property(TARGET sodium::sodium APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES "ws2_32;bcrypt")
    endif()

    _loader_version_from_file("${_SODIUM_INCLUDE_DIR}/sodium/version.h"
        "SODIUM_VERSION_STRING[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/libsodium*.dll")
endfunction()
