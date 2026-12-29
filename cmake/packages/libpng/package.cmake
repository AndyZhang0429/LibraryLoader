# libpng: PNG image codec (https://www.libpng.org/)
# Built against the zlib package so the compression backend matches.

set(PKG_DEPENDS zlib)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS png::png)
set(PKG_VERSION "1.6.44")
set(PKG_LOCATE_HEADER "include/png.h")
set(PKG_LOCATE_GLOBS "lib*/libpng16.*" "lib*/libpng.*" "lib*/png16.lib")
set(PKG_CMAKE_ARGS
    -DPNG_SHARED=OFF
    -DPNG_STATIC=ON
    -DPNG_TESTS=OFF
    -DPNG_TOOLS=OFF)

get_property(_png_zlib GLOBAL PROPERTY LOADER_PACKAGE_PREFIX_zlib)
if(_png_zlib)
    list(APPEND PKG_CMAKE_ARGS "-DZLIB_ROOT=${_png_zlib}")
endif()

set(PKG_SOURCE_URLS
    "https://github.com/pnggroup/libpng/archive/refs/tags/v1.6.44.tar.gz")

function(pkg_libpng_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/png.h"
        "PNG_LIBPNG_VER_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/png.h"
        "PNG_LIBPNG_VER_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/png.h"
        "PNG_LIBPNG_VER_RELEASE[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_libpng_declare)
    if(TARGET png::png)
        return()
    endif()

    find_path(_PNG_INCLUDE_DIR png.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_PNG_LIBRARY NAMES png16 png
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _PNG_INCLUDE_DIR OR NOT _PNG_LIBRARY)
        message(FATAL_ERROR
            "pkg_libpng_declare: libpng not found under ${PKG_PREFIX}\n"
            "  include: ${_PNG_INCLUDE_DIR}\n"
            "  library: ${_PNG_LIBRARY}")
    endif()

    add_library(png::png UNKNOWN IMPORTED GLOBAL)
    set_target_properties(png::png PROPERTIES
        IMPORTED_LOCATION "${_PNG_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_PNG_INCLUDE_DIR}")

    if(TARGET ZLIB::ZLIB)
        set_property(TARGET png::png APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES ZLIB::ZLIB)
    endif()

    _loader_version_from_file("${_PNG_INCLUDE_DIR}/png.h"
        "PNG_LIBPNG_VER_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_PNG_INCLUDE_DIR}/png.h"
        "PNG_LIBPNG_VER_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_PNG_INCLUDE_DIR}/png.h"
        "PNG_LIBPNG_VER_RELEASE[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/libpng*.dll")
endfunction()
