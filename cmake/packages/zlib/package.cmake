# zlib: gzip / deflate decompression

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_FIND_VARS ZLIB_ROOT)
set(PKG_TARGETS ZLIB::ZLIB)
set(PKG_VERSION "1.3.1")
set(PKG_CMAKE_ARGS
    -DZLIB_BUILD_EXAMPLES=OFF
    -DZLIB_BUILD_SHARED=OFF)

set(PKG_LOCATE_HEADER "include/zlib.h")
set(PKG_LOCATE_GLOBS
    "lib*/libz.*" "lib*/libzlib.*"
    "lib*/zlib.lib" "lib*/zlibstatic.lib")

set(PKG_URLS
    "https://github.com/madler/zlib/releases/download/v1.3.1/zlib-1.3.1.tar.gz"
    "https://zlib.net/zlib-1.3.1.tar.gz")

# Version of an install root; used before the package is declared so that an
# auto-discovered install outside the requested range can be rejected early.
function(pkg_zlib_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/zlib.h"
        "ZLIB_VERSION[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_zlib_declare)
    if(TARGET ZLIB::ZLIB)
        return()
    endif()

    if(PKG_IMPORT_ONLY OR EXISTS "${PKG_PREFIX}/.ready")
        find_path(_ZLIB_INCLUDE_DIR zlib.h
            HINTS "${PKG_PREFIX}"
            PATH_SUFFIXES include)
        find_library(_ZLIB_LIBRARY NAMES zlib z zlibstatic
            HINTS "${PKG_PREFIX}"
            PATH_SUFFIXES lib)

        if(NOT _ZLIB_INCLUDE_DIR OR NOT _ZLIB_LIBRARY)
            message(FATAL_ERROR
                "pkg_zlib_declare: zlib not found under ${PKG_PREFIX}\n"
                "  include: ${_ZLIB_INCLUDE_DIR}\n"
                "  library: ${_ZLIB_LIBRARY}")
        endif()

        add_library(ZLIB::ZLIB UNKNOWN IMPORTED GLOBAL)
        set_target_properties(ZLIB::ZLIB PROPERTIES
            IMPORTED_LOCATION "${_ZLIB_LIBRARY}"
            INTERFACE_INCLUDE_DIRECTORIES "${_ZLIB_INCLUDE_DIR}")

        _loader_version_from_file(
            "${_ZLIB_INCLUDE_DIR}/zlib.h"
            "ZLIB_VERSION[ \t]+\"([0-9]+\\.[0-9]+\\.[0-9]+)\""
            _zlib_version)
        if(_zlib_version)
            set(PKG_RESOLVED_VERSION "${_zlib_version}" PARENT_SCOPE)
        endif()

        # MinGW names the DLL libzlib.dll (not zlib1.dll); register it as well.
        register_package_dlls("${PKG_PREFIX}/bin/*zlib*.dll")
        return()
    endif()

    find_package(ZLIB REQUIRED)
    demote_runtime_includes(ZLIB::ZLIB)

    if(ZLIB_VERSION_STRING)
        set(PKG_RESOLVED_VERSION "${ZLIB_VERSION_STRING}" PARENT_SCOPE)
    elseif(ZLIB_INCLUDE_DIR)
        _loader_version_from_file(
            "${ZLIB_INCLUDE_DIR}/zlib.h"
            "ZLIB_VERSION[ \t]+\"([0-9]+\\.[0-9]+\\.[0-9]+)\""
            _zlib_version)
        if(_zlib_version)
            set(PKG_RESOLVED_VERSION "${_zlib_version}" PARENT_SCOPE)
        endif()
    endif()

    if(WIN32 AND ZLIB_INCLUDE_DIR)
        get_filename_component(_root "${ZLIB_INCLUDE_DIR}" DIRECTORY)
        register_package_dlls("${_root}/bin/*zlib*.dll")
    endif()
endfunction()
