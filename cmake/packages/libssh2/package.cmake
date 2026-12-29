# libssh2: SSH2 client library (https://github.com/libssh2/libssh2)
# Uses OpenSSL as its crypto backend, so the recipe depends on the openssl
# package: load_package() loads and declares it before this one.

set(PKG_DEPENDS openssl)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS libssh2::libssh2)
set(PKG_VERSION "1.11.1")
set(PKG_LOCATE_HEADER "include/libssh2.h")
set(PKG_LOCATE_GLOBS "lib*/libssh2.*" "lib*/libssh2.lib")
set(PKG_CMAKE_ARGS
    -DCRYPTO_BACKEND=OpenSSL
    -DBUILD_SHARED_LIBS=OFF
    -DBUILD_EXAMPLES=OFF
    -DBUILD_TESTING=OFF
    -DENABLE_ZLIB_COMPRESSION=OFF)

# The build needs the OpenSSL install, not just its imported targets.
get_property(_libssh2_openssl_prefix GLOBAL PROPERTY LOADER_PACKAGE_PREFIX_openssl)
if(_libssh2_openssl_prefix)
    list(APPEND PKG_CMAKE_ARGS "-DOPENSSL_ROOT_DIR=${_libssh2_openssl_prefix}")
endif()

set(PKG_SOURCE_URLS
    "https://github.com/libssh2/libssh2/releases/download/libssh2-1.11.1/libssh2-1.11.1.tar.gz")

# Version of an install root; used before the package is declared so that an
# auto-discovered install outside the requested range can be rejected early.
function(pkg_libssh2_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/libssh2.h"
        "LIBSSH2_VERSION[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_libssh2_declare)
    if(TARGET libssh2::libssh2)
        return()
    endif()

    find_path(_LIBSSH2_INCLUDE_DIR libssh2.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_LIBSSH2_LIBRARY NAMES ssh2 libssh2
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _LIBSSH2_INCLUDE_DIR OR NOT _LIBSSH2_LIBRARY)
        message(FATAL_ERROR
            "pkg_libssh2_declare: libssh2 not found under ${PKG_PREFIX}\n"
            "  include: ${_LIBSSH2_INCLUDE_DIR}\n"
            "  library: ${_LIBSSH2_LIBRARY}")
    endif()

    add_library(libssh2::libssh2 STATIC IMPORTED GLOBAL)
    set_target_properties(libssh2::libssh2 PROPERTIES
        IMPORTED_LOCATION "${_LIBSSH2_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_LIBSSH2_INCLUDE_DIR}")

    # A static libssh2 keeps its crypto dependency private; link OpenSSL anyway
    # so a dependent executable resolves the crypto symbols.
    if(TARGET OpenSSL::Crypto)
        set_target_properties(libssh2::libssh2 PROPERTIES
            INTERFACE_LINK_LIBRARIES "OpenSSL::Crypto")
    endif()
    if(WIN32)
        set_property(TARGET libssh2::libssh2 APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES ws2_32)
    endif()

    _loader_version_from_file("${_LIBSSH2_INCLUDE_DIR}/libssh2.h"
        "LIBSSH2_VERSION[ \t]+\"([0-9.]+)\"" _libssh2_version)
    if(_libssh2_version)
        set(PKG_RESOLVED_VERSION "${_libssh2_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/*ssh2*.dll")
endfunction()
