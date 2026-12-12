# Ogg: container format used by Vorbis and Opus (https://xiph.org/ogg/)
# Autotools build.

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM make)
set(PKG_VERSION "1.3.5")
set(PKG_LOCATE_HEADER "include/ogg/ogg.h")
set(PKG_LOCATE_GLOBS "lib*/libogg.*" "lib*/ogg.lib")
set(PKG_URLS
    "https://github.com/xiph/ogg/releases/download/v1.3.5/libogg-1.3.5.tar.gz"
    "https://downloads.xiph.org/releases/ogg/libogg-1.3.5.tar.gz")

find_program(_OGG_BASH NAMES bash)
if(NOT _OGG_BASH)
    foreach(_candidate
            "D:/msys64/usr/bin/bash.exe"
            "C:/msys64/usr/bin/bash.exe"
            "C:/Program Files/Git/bin/bash.exe")
        if(EXISTS "${_candidate}")
            set(_OGG_BASH "${_candidate}")
            break()
        endif()
    endforeach()
endif()

if(_OGG_BASH)
    set(_ogg_configure
        "${CMAKE_COMMAND}" -E env
        "CC=${CMAKE_C_COMPILER}"
        "CXX=${CMAKE_CXX_COMPILER}"
        "${_OGG_BASH}" "configure"
        "--prefix=${PKG_PREFIX}"
        "--enable-static" "--disable-shared")

    if(WIN32 AND CMAKE_C_COMPILER)
        execute_process(
            COMMAND "${CMAKE_C_COMPILER}" -dumpmachine
            OUTPUT_VARIABLE _ogg_triplet
            OUTPUT_STRIP_TRAILING_WHITESPACE
            ERROR_QUIET)
        if(_ogg_triplet)
            list(APPEND _ogg_configure
                "--build=${_ogg_triplet}" "--host=${_ogg_triplet}")
        endif()
    endif()

    set(PKG_CONFIGURE_COMMAND ${_ogg_configure})
endif()

function(pkg_ogg_declare)
    if(TARGET ogg::ogg)
        return()
    endif()

    find_path(_OGG_INCLUDE_DIR ogg/ogg.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_OGG_LIBRARY NAMES ogg
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _OGG_INCLUDE_DIR OR NOT _OGG_LIBRARY)
        message(FATAL_ERROR
            "pkg_ogg_declare: Ogg not found under ${PKG_PREFIX}\n"
            "  include: ${_OGG_INCLUDE_DIR}\n"
            "  library: ${_OGG_LIBRARY}")
    endif()

    add_library(ogg::ogg UNKNOWN IMPORTED GLOBAL)
    set_target_properties(ogg::ogg PROPERTIES
        IMPORTED_LOCATION "${_OGG_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_OGG_INCLUDE_DIR}")

    register_package_dlls("${PKG_PREFIX}/bin/ogg*.dll")
endfunction()
