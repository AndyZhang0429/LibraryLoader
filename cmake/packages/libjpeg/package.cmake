# libjpeg: IJG reference JPEG codec (https://www.ijg.org/)
# Autotools build. libjpeg-turbo is the faster, API-compatible alternative that
# this loader also provides (`libjpeg-turbo`); pick one of the two per project.

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM make)
set(PKG_VERSION "9f")
set(PKG_LOCATE_HEADER "include/jpeglib.h")
set(PKG_LOCATE_GLOBS "lib*/libjpeg.*" "lib*/jpeg.lib")
set(PKG_SOURCE_URLS
    "https://www.ijg.org/files/jpegsrc.v9f.tar.gz")

_loader_find_bash(_JPEG_BASH _JPEG_BASH_KIND)

if(_JPEG_BASH)
    _loader_safe_compilers(_JPEG_CC _JPEG_CXX)
    set(_jpeg_configure
        "${CMAKE_COMMAND}" -E env
        "CC=${_JPEG_CC}"
        "CXX=${_JPEG_CXX}"
        "${_JPEG_BASH}" "configure"
        "--prefix=${PKG_PREFIX}"
        "--enable-static" "--disable-shared")

    if(WIN32 AND CMAKE_C_COMPILER)
        execute_process(
            COMMAND "${CMAKE_C_COMPILER}" -dumpmachine
            OUTPUT_VARIABLE _jpeg_triplet
            OUTPUT_STRIP_TRAILING_WHITESPACE
            ERROR_QUIET)
        if(_jpeg_triplet)
            list(APPEND _jpeg_configure
                "--build=${_jpeg_triplet}" "--host=${_jpeg_triplet}")
        endif()
    endif()

    set(PKG_CONFIGURE_COMMAND ${_jpeg_configure})
endif()

function(pkg_libjpeg_declare)
    if(TARGET libjpeg::jpeg)
        return()
    endif()

    find_path(_LIBJPEG_INCLUDE_DIR jpeglib.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_LIBJPEG_LIBRARY NAMES jpeg libjpeg
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _LIBJPEG_INCLUDE_DIR OR NOT _LIBJPEG_LIBRARY)
        message(FATAL_ERROR
            "pkg_libjpeg_declare: libjpeg not found under ${PKG_PREFIX}\n"
            "  include: ${_LIBJPEG_INCLUDE_DIR}\n"
            "  library: ${_LIBJPEG_LIBRARY}")
    endif()

    # Distinct target name: libjpeg-turbo already provides jpeg::jpeg.
    add_library(libjpeg::jpeg UNKNOWN IMPORTED GLOBAL)
    set_target_properties(libjpeg::jpeg PROPERTIES
        IMPORTED_LOCATION "${_LIBJPEG_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_LIBJPEG_INCLUDE_DIR}")

    # The IJG headers carry no release version macro (JPEG_LIB_VERSION is the
    # ABI level), so the recipe version is used for cache builds only.
    register_package_dlls(
        "${PKG_PREFIX}/bin/jpeg*.dll"
        "${PKG_PREFIX}/bin/libjpeg*.dll")
endfunction()
