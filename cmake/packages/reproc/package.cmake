# reproc: cross-platform process library (C99/C++11)
# (https://github.com/DaanDeMeyer/reproc)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS "reproc::reproc;reproc::reproc++")
set(PKG_VERSION "14.2.7")
set(PKG_LOCATE_HEADER "include/reproc/reproc.h")
set(PKG_LOCATE_GLOBS "lib*/libreproc.*" "lib*/reproc.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DREPROC++=ON
    -DREPROC_INSTALL_PKGCONFIG=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/DaanDeMeyer/reproc/archive/refs/tags/v14.2.7.tar.gz")

function(pkg_reproc_declare)
    if(TARGET reproc::reproc)
        return()
    endif()

    find_path(_REPROC_INCLUDE_DIR reproc/reproc.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_REPROC_C_LIBRARY NAMES reproc
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)
    find_library(_REPROC_CXX_LIBRARY NAMES reproc++
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _REPROC_INCLUDE_DIR OR NOT _REPROC_C_LIBRARY)
        message(FATAL_ERROR
            "pkg_reproc_declare: reproc not found under ${PKG_PREFIX}\n"
            "  include: ${_REPROC_INCLUDE_DIR}\n"
            "  library: ${_REPROC_C_LIBRARY}")
    endif()

    add_library(reproc::reproc UNKNOWN IMPORTED GLOBAL)
    set_target_properties(reproc::reproc PROPERTIES
        IMPORTED_LOCATION "${_REPROC_C_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_REPROC_INCLUDE_DIR}")

    if(_REPROC_CXX_LIBRARY)
        add_library(reproc::reproc++ UNKNOWN IMPORTED GLOBAL)
        set_target_properties(reproc::reproc++ PROPERTIES
            IMPORTED_LOCATION "${_REPROC_CXX_LIBRARY}"
            INTERFACE_INCLUDE_DIRECTORIES "${_REPROC_INCLUDE_DIR}")
        set_property(TARGET reproc::reproc++ APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES reproc::reproc)

        if(UNIX)
            find_package(Threads QUIET)
            if(TARGET Threads::Threads)
                set_property(TARGET reproc::reproc++ APPEND PROPERTY
                    INTERFACE_LINK_LIBRARIES Threads::Threads)
            endif()
        endif()
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/reproc*.dll")
endfunction()
