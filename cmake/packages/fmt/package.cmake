# fmt: text formatting library (https://github.com/fmtlib/fmt)

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS fmt::fmt)
set(PKG_VERSION "12.2.1")
set(PKG_LOCATE_HEADER "include/fmt/base.h")
set(PKG_LOCATE_GLOBS "lib*/libfmt.*" "lib*/fmt.lib")
set(PKG_CMAKE_ARGS
    -DFMT_TEST=OFF
    -DFMT_DOC=OFF
    -DFMT_INSTALL=ON
    -DBUILD_SHARED_LIBS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/fmtlib/fmt/archive/refs/tags/12.2.1.tar.gz")

# Version of an install root; used before the package is declared so that an
# auto-discovered install outside the requested range can be rejected early.
function(pkg_fmt_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/fmt/base.h"
        "FMT_VERSION[ \t]+([0-9]+)" _number)
    if(NOT "${_number}" STREQUAL "")
        math(EXPR _major "${_number} / 10000")
        math(EXPR _minor "(${_number} / 100) % 100")
        math(EXPR _patch "${_number} % 100")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_fmt_declare)
    if(TARGET fmt::fmt)
        return()
    endif()

    find_path(_FMT_INCLUDE_DIR fmt/base.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_FMT_LIBRARY NAMES fmt
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _FMT_INCLUDE_DIR OR NOT _FMT_LIBRARY)
        message(FATAL_ERROR
            "pkg_fmt_declare: fmt not found under ${PKG_PREFIX}\n"
            "  include: ${_FMT_INCLUDE_DIR}\n"
            "  library: ${_FMT_LIBRARY}")
    endif()

    add_library(fmt::fmt STATIC IMPORTED GLOBAL)
    set_target_properties(fmt::fmt PROPERTIES
        IMPORTED_LOCATION "${_FMT_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_FMT_INCLUDE_DIR}")

    # FMT_VERSION is major*10000 + minor*100 + patch.
    _loader_version_from_file("${_FMT_INCLUDE_DIR}/fmt/base.h"
        "FMT_VERSION[ \t]+([0-9]+)" _fmt_version_number)
    if(_fmt_version_number)
        math(EXPR _major "${_fmt_version_number} / 10000")
        math(EXPR _minor "(${_fmt_version_number} / 100) % 100")
        math(EXPR _patch "${_fmt_version_number} % 100")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/*fmt*.dll")
endfunction()
