# cgltf: single-header glTF 2.0 loader (https://github.com/jkuhlmann/cgltf)
# Header-only package: define CGLTF_IMPLEMENTATION in one source file to build
# the implementation.

set(PKG_METHOD headers)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_TARGETS cgltf::cgltf)
set(PKG_VERSION "1.14")
set(PKG_LOCATE_HEADER "include/cgltf.h")
set(PKG_HEADERS "cgltf.h")
set(PKG_SOURCE_URLS
    "https://github.com/jkuhlmann/cgltf/archive/refs/tags/v1.14.tar.gz")

function(pkg_cgltf_declare)
    if(TARGET cgltf::cgltf)
        return()
    endif()

    find_path(_CGLTF_INCLUDE_DIR cgltf.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _CGLTF_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_cgltf_declare: cgltf.h not found under ${PKG_PREFIX}")
    endif()

    add_library(cgltf::cgltf INTERFACE IMPORTED GLOBAL)
    set_target_properties(cgltf::cgltf PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_CGLTF_INCLUDE_DIR}")
endfunction()
