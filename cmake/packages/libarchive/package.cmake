# libarchive: streaming archive and compression library
# (https://libarchive.org/)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS archive::archive)
set(PKG_VERSION "3.7.7")
set(PKG_LOCATE_HEADER "include/archive.h")
set(PKG_LOCATE_GLOBS "lib*/libarchive.*" "lib*/archive.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DENABLE_TEST=OFF
    -DENABLE_WERROR=OFF
    -DENABLE_OPENSSL=OFF
    -DENABLE_LIBXML2=OFF
    -DENABLE_EXPAT=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/libarchive/libarchive/releases/download/v3.7.7/libarchive-3.7.7.tar.gz")

function(pkg_libarchive_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/archive.h"
        "ARCHIVE_VERSION_ONLY_STRING[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_libarchive_declare)
    if(TARGET archive::archive)
        return()
    endif()

    find_path(_ARCHIVE_INCLUDE_DIR archive.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_ARCHIVE_LIBRARY NAMES archive
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _ARCHIVE_INCLUDE_DIR OR NOT _ARCHIVE_LIBRARY)
        message(FATAL_ERROR
            "pkg_libarchive_declare: libarchive not found under ${PKG_PREFIX}\n"
            "  include: ${_ARCHIVE_INCLUDE_DIR}\n"
            "  library: ${_ARCHIVE_LIBRARY}")
    endif()

    add_library(archive::archive UNKNOWN IMPORTED GLOBAL)
    set_target_properties(archive::archive PROPERTIES
        IMPORTED_LOCATION "${_ARCHIVE_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_ARCHIVE_INCLUDE_DIR}")

    if(WIN32)
        set_property(TARGET archive::archive APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES "ws2_32;crypt32")
    endif()

    _loader_version_from_file("${_ARCHIVE_INCLUDE_DIR}/archive.h"
        "ARCHIVE_VERSION_ONLY_STRING[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/archive*.dll")
endfunction()
