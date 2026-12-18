# dylib: cross-platform wrapper around dynamic loading (single header)
# (https://github.com/martin-olivier/dylib)
# Header-only package.

set(PKG_METHOD headers)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_TARGETS dylib::dylib)
set(PKG_VERSION "3.0.1")
set(PKG_LOCATE_HEADER "include/dylib.hpp")
set(PKG_HEADERS "include=include")
set(PKG_URLS
    "https://github.com/martin-olivier/dylib/archive/refs/tags/v3.0.1.tar.gz")

function(pkg_dylib_declare)
    if(TARGET dylib::dylib)
        return()
    endif()

    find_path(_DYLIB_INCLUDE_DIR dylib.hpp
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _DYLIB_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_dylib_declare: dylib.hpp not found under ${PKG_PREFIX}")
    endif()

    add_library(dylib::dylib INTERFACE IMPORTED GLOBAL)
    set_target_properties(dylib::dylib PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_DYLIB_INCLUDE_DIR}")

    if(UNIX AND CMAKE_DL_LIBS)
        set_property(TARGET dylib::dylib APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES "${CMAKE_DL_LIBS}")
    endif()
endfunction()
