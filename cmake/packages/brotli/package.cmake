# brotli: Accept-Encoding: br decompression

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_FIND_VARS BROTLI_ROOT)
set(PKG_TARGETS brotli::dec)
set(PKG_VERSION "1.1.0")
set(PKG_LOCATE_HEADER "include/brotli/decode.h")
set(PKG_LOCATE_GLOBS "lib*/libbrotlidec.*" "lib*/brotlidec.lib")
set(PKG_CMAKE_ARGS
    -DBROTLI_DISABLE_TESTS=ON
    -DBUILD_SHARED_LIBS=OFF)

set(PKG_SOURCE_URLS
    "https://github.com/google/brotli/archive/refs/tags/v1.1.0.tar.gz")

function(pkg_brotli_declare)
    if(TARGET brotli::dec)
        return()
    endif()

    find_path(_BROTLI_INCLUDE_DIR brotli/decode.h
        HINTS "${PKG_PREFIX}" "${BROTLI_ROOT}"
        PATH_SUFFIXES include)
    find_library(_BROTLI_DEC_LIB NAMES brotlidec brotlidec-static
        HINTS "${PKG_PREFIX}" "${BROTLI_ROOT}"
        PATH_SUFFIXES lib)
    find_library(_BROTLI_COMMON_LIB NAMES brotlicommon brotlicommon-static
        HINTS "${PKG_PREFIX}" "${BROTLI_ROOT}"
        PATH_SUFFIXES lib)

    if(NOT _BROTLI_INCLUDE_DIR OR NOT _BROTLI_DEC_LIB OR NOT _BROTLI_COMMON_LIB)
        message(FATAL_ERROR
            "pkg_brotli_declare: brotli not found\n"
            "  include: ${_BROTLI_INCLUDE_DIR}\n"
            "  dec: ${_BROTLI_DEC_LIB}\n"
            "  common: ${_BROTLI_COMMON_LIB}")
    endif()

    add_library(brotli::dec STATIC IMPORTED GLOBAL)
    set_target_properties(brotli::dec PROPERTIES
        IMPORTED_LOCATION "${_BROTLI_DEC_LIB}"
        INTERFACE_INCLUDE_DIRECTORIES "${_BROTLI_INCLUDE_DIR}"
        INTERFACE_LINK_LIBRARIES "${_BROTLI_COMMON_LIB}")

    message(STATUS "load_package(brotli): ${_BROTLI_DEC_LIB}")
endfunction()
