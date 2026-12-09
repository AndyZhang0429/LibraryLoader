# OpenSSL: TLS backend (built from source by default)

if(NOT OPENSSL_SOURCE_VERSION)
    set(OPENSSL_SOURCE_VERSION "3.5.0" CACHE STRING "OpenSSL source version to build")
endif()
set(PKG_VERSION "${OPENSSL_SOURCE_VERSION}")

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM openssl)
set(PKG_FIND_VARS OPENSSL_ROOT_DIR)
set(PKG_TARGETS OpenSSL::SSL OpenSSL::Crypto)

# Auto-detect a local OpenSSL installation (official installer / common extract
# locations).
set(PKG_SEARCH_ROOTS
    "$ENV{ProgramFiles}/OpenSSL-Win64"
    "$ENV{ProgramFiles}/OpenSSL-Win32"
    "C:/Program Files (x86)/OpenSSL-Win32"
    "C:/OpenSSL-Win64"
    "C:/OpenSSL-Win32"
    "C:/OpenSSL")
set(PKG_LOCATE_HEADER "include/openssl/ssl.h")
set(PKG_LOCATE_GLOBS "lib*/libssl.*" "lib*/ssl.lib")

set(PKG_URLS
    "https://github.com/openssl/openssl/releases/download/openssl-${OPENSSL_SOURCE_VERSION}/openssl-${OPENSSL_SOURCE_VERSION}.tar.gz"
    "https://www.openssl.org/source/openssl-${OPENSSL_SOURCE_VERSION}.tar.gz")

# OpenSSL 3 headers expose OPENSSL_VERSION_STR; older ones only have the
# version text with a trailing build date ("OpenSSL 1.1.1w  11 Sep 2023").
function(_pkg_openssl_version_from_header include_dir out)
    set(_version "")
    _loader_version_from_file("${include_dir}/openssl/opensslv.h"
        "OPENSSL_VERSION_STR[ \t]+\"([0-9.]+)\"" _version)
    if("${_version}" STREQUAL "")
        _loader_version_from_file("${include_dir}/openssl/opensslv.h"
            "OPENSSL_VERSION_TEXT[ \t]+\"OpenSSL ([0-9]+\\.[0-9]+\\.[0-9]+)" _version)
    endif()
    set(${out} "${_version}" PARENT_SCOPE)
endfunction()

# Version of an install root; used before the package is declared so that an
# auto-discovered install outside the requested range can be rejected early.
function(pkg_openssl_version root out)
    _pkg_openssl_version_from_header("${root}/include" _version)
    set(${out} "${_version}" PARENT_SCOPE)
endfunction()

function(pkg_openssl_declare)
    if(TARGET OpenSSL::SSL)
        return()
    endif()

    if(EXISTS "${PKG_PREFIX}/.ready")
        set(OPENSSL_ROOT_DIR "${PKG_PREFIX}")
        set(OPENSSL_USE_STATIC_LIBS TRUE)
    elseif(PKG_IMPORT_ONLY)
        # Existing local install: do not force static libraries, follow the
        # library type of that install.
        set(OPENSSL_ROOT_DIR "${PKG_PREFIX}")
    endif()

    find_package(OpenSSL 3.0 REQUIRED)
    demote_runtime_includes(OpenSSL::SSL OpenSSL::Crypto)

    # Report the actual imported version for the load_package() range check.
    if(OPENSSL_VERSION)
        set(PKG_RESOLVED_VERSION "${OPENSSL_VERSION}" PARENT_SCOPE)
    elseif(OPENSSL_INCLUDE_DIR)
        _pkg_openssl_version_from_header("${OPENSSL_INCLUDE_DIR}" _openssl_version)
        if(_openssl_version)
            set(PKG_RESOLVED_VERSION "${_openssl_version}" PARENT_SCOPE)
        endif()
    endif()

    if(WIN32 AND OPENSSL_INCLUDE_DIR)
        get_filename_component(_root "${OPENSSL_INCLUDE_DIR}" DIRECTORY)
        register_package_dlls(
            "${_root}/bin/libssl-*.dll"
            "${_root}/bin/libcrypto-*.dll")
    endif()
endfunction()
