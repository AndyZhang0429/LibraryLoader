# curl: the multiprotocol file transfer library (https://curl.se/)
# Built against the packages this loader already provides: OpenSSL, zlib, zstd,
# brotli and nghttp2. Each dependency prefix is handed to curl's Find modules.

set(PKG_DEPENDS "openssl;zlib;zstd;brotli;nghttp2")
set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS CURL::libcurl)
set(PKG_VERSION "8.24.0")
set(PKG_LOCATE_HEADER "include/curl/curlver.h")
set(PKG_LOCATE_GLOBS "lib*/libcurl.*" "lib*/curl.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DBUILD_CURL_EXE=OFF
    -DBUILD_TESTING=OFF
    -DCURL_USE_OPENSSL=ON
    -DCURL_USE_LIBSSH2=OFF
    -DCURL_USE_LIBPSL=OFF
    -DUSE_NGHTTP2=ON
    -DCURL_ZLIB=ON
    -DCURL_BROTLI=ON
    -DCURL_ZSTD=ON
    -DENABLE_ARES=OFF
    -DCURL_DISABLE_LDAP=ON
    -DCURL_DISABLE_LDAPS=ON
    # Man pages need Perl at build time; the library does not.
    -DBUILD_LIBCURL_DOCS=OFF
    -DBUILD_MISC_DOCS=OFF
    -DENABLE_CURL_MANUAL=OFF)

# curl's Find modules use plain find_path()/find_library(), which search
# CMAKE_PREFIX_PATH; hand every dependency prefix to the build. The semicolons
# are escaped so the list survives as a single -D argument.
set(_curl_prefixes "")
foreach(_curl_dep IN ITEMS openssl zlib zstd brotli nghttp2)
    get_property(_curl_prefix GLOBAL PROPERTY "LOADER_PACKAGE_PREFIX_${_curl_dep}")
    if(_curl_prefix)
        list(APPEND _curl_prefixes "${_curl_prefix}")
    endif()
endforeach()
if(_curl_prefixes)
    list(REMOVE_DUPLICATES _curl_prefixes)
    string(REPLACE ";" "\\;" _curl_prefixes_escaped "${_curl_prefixes}")
    list(APPEND PKG_CMAKE_ARGS "-DCMAKE_PREFIX_PATH=${_curl_prefixes_escaped}")
endif()

# FindOpenSSL also honors OPENSSL_ROOT_DIR; pass it explicitly as well.
get_property(_curl_openssl GLOBAL PROPERTY LOADER_PACKAGE_PREFIX_openssl)
if(_curl_openssl)
    list(APPEND PKG_CMAKE_ARGS "-DOPENSSL_ROOT_DIR=${_curl_openssl}")
endif()

set(PKG_SOURCE_URLS
    "https://github.com/curl/curl/releases/download/curl-8_24_0/curl-8.24.0.tar.gz")

# Version of an install root; used before the package is declared so that an
# auto-discovered install outside the requested range can be rejected early.
function(pkg_curl_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/curl/curlver.h"
        "LIBCURL_VERSION[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_curl_declare)
    if(TARGET CURL::libcurl)
        return()
    endif()

    find_path(_CURL_INCLUDE_DIR curl/curlver.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_CURL_LIBRARY NAMES curl libcurl curl_imp
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _CURL_INCLUDE_DIR OR NOT _CURL_LIBRARY)
        message(FATAL_ERROR
            "pkg_curl_declare: curl not found under ${PKG_PREFIX}\n"
            "  include: ${_CURL_INCLUDE_DIR}\n"
            "  library: ${_CURL_LIBRARY}")
    endif()

    add_library(CURL::libcurl STATIC IMPORTED GLOBAL)
    set_target_properties(CURL::libcurl PROPERTIES
        IMPORTED_LOCATION "${_CURL_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_CURL_INCLUDE_DIR}")

    # Static libcurl needs the platform libraries of its modules.
    set(_curl_system_libs "")
    if(WIN32)
        list(APPEND _curl_system_libs
            ws2_32 crypt32 bcrypt wldap32 advapi32 user32)
    endif()
    if(_curl_system_libs)
        set_target_properties(CURL::libcurl PROPERTIES
            INTERFACE_LINK_LIBRARIES "${_curl_system_libs}")
    endif()

    # A static libcurl keeps its dependencies private; link their imported
    # targets so a dependent executable resolves the symbols and links in the
    # right order.
    set(_curl_dependencies "")
    foreach(_target IN ITEMS
            OpenSSL::SSL OpenSSL::Crypto ZLIB::ZLIB
            zstd::libzstd brotli::dec nghttp2::nghttp2)
        if(TARGET "${_target}")
            list(APPEND _curl_dependencies "${_target}")
        endif()
    endforeach()
    if(_curl_dependencies)
        set_property(TARGET CURL::libcurl APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES "${_curl_dependencies}")
    endif()

    # A static libcurl on MinGW needs CURL_STATICLIB, otherwise its headers
    # declare the API as dllimport and the symbols do not resolve.
    if(WIN32 AND _CURL_LIBRARY MATCHES "\\.a$" AND NOT _CURL_LIBRARY MATCHES "\\.dll\\.a$")
        set_property(TARGET CURL::libcurl APPEND PROPERTY
            INTERFACE_COMPILE_DEFINITIONS "CURL_STATICLIB")
    endif()

    _loader_version_from_file("${_CURL_INCLUDE_DIR}/curl/curlver.h"
        "LIBCURL_VERSION[ \t]+\"([0-9.]+)\"" _curl_version)
    if(_curl_version)
        set(PKG_RESOLVED_VERSION "${_curl_version}" PARENT_SCOPE)
    endif()

    message(STATUS "load_package(curl): ${_CURL_LIBRARY}")
    register_package_dlls("${PKG_PREFIX}/bin/*curl*.dll")
endfunction()
