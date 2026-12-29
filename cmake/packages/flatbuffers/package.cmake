# FlatBuffers: zero-copy serialization (https://flatbuffers.dev/)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS flatbuffers::flatbuffers)
set(PKG_VERSION "24.3.25")
set(PKG_LOCATE_HEADER "include/flatbuffers/flatbuffers.h")
set(PKG_LOCATE_GLOBS "lib*/libflatbuffers.*" "lib*/flatbuffers.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DFLATBUFFERS_BUILD_TESTS=OFF
    -DFLATBUFFERS_BUILD_FLATLIB=ON
    -DFLATBUFFERS_BUILD_FLATC=OFF
    -DFLATBUFFERS_BUILD_SHAREDLIB=OFF
    -DFLATBUFFERS_BUILD_GRPCTEST=OFF
    -DFLATBUFFERS_INSTALL=ON)
set(PKG_SOURCE_URLS
    "https://github.com/google/flatbuffers/archive/refs/tags/v24.3.25.tar.gz")

function(pkg_flatbuffers_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/flatbuffers/base.h"
        "FLATBUFFERS_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/flatbuffers/base.h"
        "FLATBUFFERS_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/flatbuffers/base.h"
        "FLATBUFFERS_VERSION_REVISION[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_flatbuffers_declare)
    if(TARGET flatbuffers::flatbuffers)
        return()
    endif()

    find_path(_FLATBUFFERS_INCLUDE_DIR flatbuffers/flatbuffers.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_FLATBUFFERS_LIBRARY NAMES flatbuffers
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _FLATBUFFERS_INCLUDE_DIR OR NOT _FLATBUFFERS_LIBRARY)
        message(FATAL_ERROR
            "pkg_flatbuffers_declare: FlatBuffers not found under ${PKG_PREFIX}\n"
            "  include: ${_FLATBUFFERS_INCLUDE_DIR}\n"
            "  library: ${_FLATBUFFERS_LIBRARY}")
    endif()

    add_library(flatbuffers::flatbuffers UNKNOWN IMPORTED GLOBAL)
    set_target_properties(flatbuffers::flatbuffers PROPERTIES
        IMPORTED_LOCATION "${_FLATBUFFERS_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_FLATBUFFERS_INCLUDE_DIR}")

    pkg_flatbuffers_version("${PKG_PREFIX}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()
endfunction()
