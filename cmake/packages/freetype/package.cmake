# FreeType: font rendering engine (https://freetype.org/)
# Optional dependencies (HarfBuzz, Brotli) are disabled so the build stays
# self-contained; zlib is used when it is found.

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS freetype::freetype)
set(PKG_VERSION "2.13.3")
set(PKG_LOCATE_HEADER
    "include/freetype/freetype.h;include/freetype2/freetype/freetype.h")
set(PKG_LOCATE_GLOBS "lib*/libfreetype.*" "lib*/freetype.lib")
set(PKG_CMAKE_ARGS
    -DFT_DISABLE_HARFBUZZ=TRUE
    -DFT_DISABLE_BROTLI=TRUE
    -DBUILD_SHARED_LIBS=OFF)
set(PKG_SOURCE_URLS
    "https://download.savannah.gnu.org/releases/freetype/freetype-2.13.3.tar.xz"
    "https://github.com/freetype/freetype/archive/refs/tags/VER-2-13-3.tar.gz")

function(pkg_freetype_version root out)
    set(${out} "" PARENT_SCOPE)
    set(_header "")
    # MSYS2 and FreeType's own CMake install use include/freetype2; some
    # hand-made builds put the headers directly under include/.
    foreach(_candidate
            "${root}/include/freetype/freetype.h"
            "${root}/include/freetype2/freetype/freetype.h")
        if(EXISTS "${_candidate}")
            set(_header "${_candidate}")
            break()
        endif()
    endforeach()
    if(NOT _header)
        return()
    endif()
    _loader_version_from_file("${_header}"
        "FREETYPE_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_header}"
        "FREETYPE_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_header}"
        "FREETYPE_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_freetype_declare)
    if(TARGET freetype::freetype)
        return()
    endif()

    find_path(_FREETYPE_INCLUDE_DIR freetype/freetype.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include include/freetype2)
    find_library(_FREETYPE_LIBRARY NAMES freetype freetype2
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _FREETYPE_INCLUDE_DIR OR NOT _FREETYPE_LIBRARY)
        message(FATAL_ERROR
            "pkg_freetype_declare: FreeType not found under ${PKG_PREFIX}\n"
            "  include: ${_FREETYPE_INCLUDE_DIR}\n"
            "  library: ${_FREETYPE_LIBRARY}")
    endif()

    add_library(freetype::freetype UNKNOWN IMPORTED GLOBAL)
    set_target_properties(freetype::freetype PROPERTIES
        IMPORTED_LOCATION "${_FREETYPE_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_FREETYPE_INCLUDE_DIR}")

    if(TARGET ZLIB::ZLIB)
        set_property(TARGET freetype::freetype APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES ZLIB::ZLIB)
    endif()

    _loader_version_from_file("${_FREETYPE_INCLUDE_DIR}/freetype/freetype.h"
        "FREETYPE_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_FREETYPE_INCLUDE_DIR}/freetype/freetype.h"
        "FREETYPE_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_FREETYPE_INCLUDE_DIR}/freetype/freetype.h"
        "FREETYPE_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/freetype*.dll")
endfunction()
