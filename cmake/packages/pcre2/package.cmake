# pcre2: Perl-compatible regular expressions, 8-bit library
# (https://github.com/PCRE2Project/pcre2)

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS pcre2::pcre2-8)
set(PKG_VERSION "10.49")
set(PKG_LOCATE_HEADER "include/pcre2.h")
set(PKG_LOCATE_GLOBS "lib*/libpcre2-8.*" "lib*/pcre2-8.lib")
set(PKG_CMAKE_ARGS
    -DPCRE2_BUILD_PCRE2_8=ON
    -DPCRE2_BUILD_PCRE2_16=OFF
    -DPCRE2_BUILD_PCRE2_32=OFF
    -DPCRE2_SUPPORT_JIT=ON
    -DPCRE2_BUILD_TESTS=OFF
    -DPCRE2_BUILD_PCRE2GREP=OFF
    -DBUILD_SHARED_LIBS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/PCRE2Project/pcre2/releases/download/pcre2-10.49/pcre2-10.49.tar.gz")

# Version of an install root; used before the package is declared so that an
# auto-discovered install outside the requested range can be rejected early.
function(pkg_pcre2_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/pcre2.h"
        "PCRE2_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/pcre2.h"
        "PCRE2_MINOR[ \t]+([0-9]+)" _minor)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "")
        set(${out} "${_major}.${_minor}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_pcre2_declare)
    if(TARGET pcre2::pcre2-8)
        return()
    endif()

    find_path(_PCRE2_INCLUDE_DIR pcre2.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_PCRE2_LIBRARY NAMES pcre2-8
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _PCRE2_INCLUDE_DIR OR NOT _PCRE2_LIBRARY)
        message(FATAL_ERROR
            "pkg_pcre2_declare: pcre2 not found under ${PKG_PREFIX}\n"
            "  include: ${_PCRE2_INCLUDE_DIR}\n"
            "  library: ${_PCRE2_LIBRARY}")
    endif()

    add_library(pcre2::pcre2-8 STATIC IMPORTED GLOBAL)
    set_target_properties(pcre2::pcre2-8 PROPERTIES
        IMPORTED_LOCATION "${_PCRE2_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_PCRE2_INCLUDE_DIR}")

    _loader_version_from_file("${_PCRE2_INCLUDE_DIR}/pcre2.h"
        "PCRE2_MAJOR[ \t]+([0-9]+)" _pcre2_major)
    _loader_version_from_file("${_PCRE2_INCLUDE_DIR}/pcre2.h"
        "PCRE2_MINOR[ \t]+([0-9]+)" _pcre2_minor)
    if(NOT "${_pcre2_major}" STREQUAL "" AND NOT "${_pcre2_minor}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_pcre2_major}.${_pcre2_minor}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/*pcre2*.dll")
endfunction()
