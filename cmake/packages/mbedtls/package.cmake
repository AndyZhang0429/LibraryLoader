# mbedTLS: TLS and crypto library (https://www.trustedfirmware.org/projects/mbed-tls/)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_VERSION "3.6.2")
set(PKG_TARGETS "mbedtls::mbedtls;mbedtls::mbedx509;mbedtls::mbedcrypto")
set(PKG_LOCATE_HEADER "include/mbedtls/version.h")
set(PKG_LOCATE_GLOBS "lib*/libmbedtls.*" "lib*/mbedtls.lib")
set(PKG_CMAKE_ARGS
    -DENABLE_PROGRAMS=OFF
    -DENABLE_TESTING=OFF
    -DUSE_SHARED_MBEDTLS_LIBRARY=OFF
    -DUSE_STATIC_MBEDTLS_LIBRARY=ON
    -DMBEDTLS_FATAL_WARNINGS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/Mbed-TLS/mbedtls/releases/download/mbedtls-3.6.2/mbedtls-3.6.2.tar.bz2")

function(pkg_mbedtls_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/mbedtls/version.h"
        "MBEDTLS_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/mbedtls/version.h"
        "MBEDTLS_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/mbedtls/version.h"
        "MBEDTLS_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_mbedtls_declare)
    if(TARGET mbedtls::mbedcrypto)
        return()
    endif()

    find_path(_MBEDTLS_INCLUDE_DIR mbedtls/version.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_MBEDTLS_LIBRARY NAMES mbedtls
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)
    find_library(_MBEDX509_LIBRARY NAMES mbedx509
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)
    find_library(_MBEDCRYPTO_LIBRARY NAMES mbedcrypto
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _MBEDTLS_INCLUDE_DIR OR NOT _MBEDTLS_LIBRARY OR NOT _MBEDCRYPTO_LIBRARY)
        message(FATAL_ERROR
            "pkg_mbedtls_declare: mbedTLS not found under ${PKG_PREFIX}\n"
            "  include : ${_MBEDTLS_INCLUDE_DIR}\n"
            "  mbedtls : ${_MBEDTLS_LIBRARY}\n"
            "  mbedx509: ${_MBEDX509_LIBRARY}\n"
            "  crypto  : ${_MBEDCRYPTO_LIBRARY}")
    endif()

    set(_targets "")
    foreach(_pair IN ITEMS "mbedtls::mbedtls:${_MBEDTLS_LIBRARY}" "mbedtls::mbedx509:${_MBEDX509_LIBRARY}" "mbedtls::mbedcrypto:${_MBEDCRYPTO_LIBRARY}")
        string(REPLACE "::" "|" _name "${_pair}")
        string(REPLACE ":" ";" _parts "${_pair}")
        list(GET _parts 0 _target)
        list(GET _parts 1 _library)
        if(_library)
            add_library("${_target}" UNKNOWN IMPORTED GLOBAL)
            set_target_properties("${_target}" PROPERTIES
                IMPORTED_LOCATION "${_library}"
                INTERFACE_INCLUDE_DIRECTORIES "${_MBEDTLS_INCLUDE_DIR}")
            list(APPEND _targets "${_target}")
        endif()
    endforeach()

    if(TARGET mbedtls::mbedtls AND TARGET mbedtls::mbedx509)
        set_property(TARGET mbedtls::mbedtls APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES mbedtls::mbedx509)
    endif()
    if(TARGET mbedtls::mbedx509 AND TARGET mbedtls::mbedcrypto)
        set_property(TARGET mbedtls::mbedx509 APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES mbedtls::mbedcrypto)
    endif()

    set(PKG_TARGETS "${_targets}" PARENT_SCOPE)

    _loader_version_from_file("${_MBEDTLS_INCLUDE_DIR}/mbedtls/version.h"
        "MBEDTLS_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_MBEDTLS_INCLUDE_DIR}/mbedtls/version.h"
        "MBEDTLS_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_MBEDTLS_INCLUDE_DIR}/mbedtls/version.h"
        "MBEDTLS_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/*mbed*.dll")
endfunction()
