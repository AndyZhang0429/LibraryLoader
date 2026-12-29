# libjpeg-turbo: JPEG codec (https://libjpeg-turbo.org/)

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS jpeg::jpeg)
set(PKG_VERSION "3.0.4")
set(PKG_LOCATE_HEADER "include/jpeglib.h")
set(PKG_LOCATE_GLOBS "lib*/libjpeg.*" "lib*/jpeg.lib" "lib*/jpeg-static.lib")
set(PKG_CMAKE_ARGS
    -DENABLE_SHARED=OFF
    -DENABLE_STATIC=ON
    -DWITH_TURBOJPEG=OFF
    -DWITH_TOOLS=OFF
    -DWITH_TESTS=OFF
    -DWITH_JAVA=OFF
    -DWITH_12BIT=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/libjpeg-turbo/libjpeg-turbo/releases/download/3.0.4/libjpeg-turbo-3.0.4.tar.gz")

function(pkg_libjpeg_turbo_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/jconfig.h"
        "LIBJPEG_TURBO_VERSION[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_libjpeg_turbo_declare)
    if(TARGET jpeg::jpeg)
        return()
    endif()

    find_path(_JPEG_INCLUDE_DIR jpeglib.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_JPEG_LIBRARY NAMES jpeg jpeg-static
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _JPEG_INCLUDE_DIR OR NOT _JPEG_LIBRARY)
        message(FATAL_ERROR
            "pkg_libjpeg_turbo_declare: libjpeg not found under ${PKG_PREFIX}\n"
            "  include: ${_JPEG_INCLUDE_DIR}\n"
            "  library: ${_JPEG_LIBRARY}")
    endif()

    add_library(jpeg::jpeg UNKNOWN IMPORTED GLOBAL)
    set_target_properties(jpeg::jpeg PROPERTIES
        IMPORTED_LOCATION "${_JPEG_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_JPEG_INCLUDE_DIR}")

    _loader_version_from_file("${_JPEG_INCLUDE_DIR}/jconfig.h"
        "LIBJPEG_TURBO_VERSION[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/libjpeg*.dll" "${PKG_PREFIX}/bin/jpeg*.dll")
endfunction()
