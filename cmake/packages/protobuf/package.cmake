# Protocol Buffers: language-neutral serialization (https://protobuf.dev/)
# Building protobuf from source needs abseil and a long compile, so this package
# is local only: it uses an existing install (vcpkg/conan/a hand build) and asks
# for the prefix with the picker when nothing is found.

set(PKG_AUTO_DOWNLOAD OFF)
set(PKG_VERSION "")
set(PKG_LOCATE_HEADER "include/google/protobuf/message.h")
set(PKG_LOCATE_GLOBS "lib*/libprotobuf.*" "lib*/protobuf.lib")

function(pkg_protobuf_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/google/protobuf/port_def.inc"
        "PROTOBUF_VERSION[ \t]+([0-9]+)" _number)
    if(NOT "${_number}" STREQUAL "")
        # PROTOBUF_VERSION is major*1000000 + minor*1000 + patch.
        math(EXPR _major "${_number} / 1000000")
        math(EXPR _minor "(${_number} / 1000) % 1000")
        math(EXPR _patch "${_number} % 1000")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_protobuf_declare)
    if(TARGET protobuf::libprotobuf)
        return()
    endif()

    find_path(_PROTOBUF_INCLUDE_DIR google/protobuf/message.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_PROTOBUF_LIBRARY NAMES protobuf libprotobuf
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _PROTOBUF_INCLUDE_DIR OR NOT _PROTOBUF_LIBRARY)
        message(FATAL_ERROR
            "pkg_protobuf_declare: protobuf not found under ${PKG_PREFIX}\n"
            "  include: ${_PROTOBUF_INCLUDE_DIR}\n"
            "  library: ${_PROTOBUF_LIBRARY}")
    endif()

    add_library(protobuf::libprotobuf UNKNOWN IMPORTED GLOBAL)
    set_target_properties(protobuf::libprotobuf PROPERTIES
        IMPORTED_LOCATION "${_PROTOBUF_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_PROTOBUF_INCLUDE_DIR}")

    pkg_protobuf_version("${PKG_PREFIX}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/libprotobuf*.dll")
endfunction()
