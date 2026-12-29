# nghttp2: HTTP/2 client (library only, no app/tests)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_FIND_VARS NGHTTP2_ROOT)
set(PKG_TARGETS nghttp2::nghttp2)
set(PKG_VERSION "1.64.0")
set(PKG_LOCATE_HEADER "include/nghttp2/nghttp2.h")
set(PKG_LOCATE_GLOBS "lib*/libnghttp2.*" "lib*/nghttp2.lib")
set(PKG_CMAKE_ARGS
    -DENABLE_LIB_ONLY=ON
    -DENABLE_STATIC_LIB=ON
    -DENABLE_SHARED_LIB=OFF
    -DENABLE_APP=OFF
    -DENABLE_EXAMPLES=OFF
    -DENABLE_HPACK_TOOLS=OFF
    -DENABLE_ASIO_LIB=OFF
    -DENABLE_PYTHON_BINDINGS=OFF
    -DENABLE_FAIL2BAN=OFF
    -DENABLE_TESTING=OFF
    -DENABLE_DEBUG=OFF
    -DENABLE_WERROR=OFF)

set(PKG_SOURCE_URLS
    "https://github.com/nghttp2/nghttp2/releases/download/v1.64.0/nghttp2-1.64.0.tar.gz")

function(pkg_nghttp2_declare)
    if(TARGET nghttp2::nghttp2)
        return()
    endif()

    find_path(_NGHTTP2_INCLUDE_DIR nghttp2/nghttp2.h
        HINTS "${PKG_PREFIX}" "${NGHTTP2_ROOT}"
        PATH_SUFFIXES include)
    find_library(_NGHTTP2_LIBRARY NAMES nghttp2 nghttp2_static libnghttp2
        HINTS "${PKG_PREFIX}" "${NGHTTP2_ROOT}"
        PATH_SUFFIXES lib lib64)

    if(NOT _NGHTTP2_INCLUDE_DIR OR NOT _NGHTTP2_LIBRARY)
        message(FATAL_ERROR
            "pkg_nghttp2_declare: nghttp2 not found\n"
            "  include: ${_NGHTTP2_INCLUDE_DIR}\n"
            "  library: ${_NGHTTP2_LIBRARY}")
    endif()

    add_library(nghttp2::nghttp2 STATIC IMPORTED GLOBAL)
    set_target_properties(nghttp2::nghttp2 PROPERTIES
        IMPORTED_LOCATION "${_NGHTTP2_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_NGHTTP2_INCLUDE_DIR}")

    _loader_version_from_file(
        "${_NGHTTP2_INCLUDE_DIR}/nghttp2/nghttp2ver.h"
        "NGHTTP2_VERSION[ \t]+\"([0-9.]+)\""
        _nghttp2_version)
    if(_nghttp2_version)
        set(PKG_RESOLVED_VERSION "${_nghttp2_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/*nghttp2*.dll")

    message(STATUS "load_package(nghttp2): ${_NGHTTP2_LIBRARY}")
endfunction()
