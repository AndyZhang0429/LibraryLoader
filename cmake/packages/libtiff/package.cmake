# libtiff: TIFF image format support (https://libtiff.gitlab.io/libtiff/)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS tiff::tiff)
set(PKG_VERSION "4.7.0")
set(PKG_LOCATE_HEADER "include/tiff.h")
set(PKG_LOCATE_GLOBS "lib*/libtiff.*" "lib*/tiff.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -Dtiff-tools=OFF
    -Dtiff-tests=OFF
    -Dtiff-contrib=OFF
    -Dtiff-docs=OFF)
set(PKG_SOURCE_URLS
    "https://download.osgeo.org/libtiff/tiff-4.7.0.tar.gz"
    "https://gitlab.com/libtiff/libtiff/-/archive/v4.7.0/libtiff-v4.7.0.tar.gz")

function(pkg_libtiff_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/tiffvers.h"
        "LIBTIFF, Version ([0-9.]+)" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_libtiff_declare)
    if(TARGET tiff::tiff)
        return()
    endif()

    find_path(_TIFF_INCLUDE_DIR tiff.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_TIFF_LIBRARY NAMES tiff
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _TIFF_INCLUDE_DIR OR NOT _TIFF_LIBRARY)
        message(FATAL_ERROR
            "pkg_libtiff_declare: libtiff not found under ${PKG_PREFIX}\n"
            "  include: ${_TIFF_INCLUDE_DIR}\n"
            "  library: ${_TIFF_LIBRARY}")
    endif()

    add_library(tiff::tiff UNKNOWN IMPORTED GLOBAL)
    set_target_properties(tiff::tiff PROPERTIES
        IMPORTED_LOCATION "${_TIFF_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_TIFF_INCLUDE_DIR}")

    pkg_libtiff_version("${PKG_PREFIX}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/tiff*.dll")
endfunction()
