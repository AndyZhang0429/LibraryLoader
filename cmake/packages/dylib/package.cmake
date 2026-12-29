# dylib: cross-platform C++ wrapper around dynamic loading
# (https://github.com/martin-olivier/dylib)
# Since v3 it is a compiled library (src/dylib.cpp, symbols.cpp, demangle.cpp,
# format.cpp), so the loader compiles it into the package cache like any other
# CMake project; the public header is dylib.hpp.

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS dylib::dylib)
set(PKG_VERSION "3.0.1")
set(PKG_LOCATE_HEADER "include/dylib.hpp")
set(PKG_LOCATE_GLOBS "lib*/libdylib.*" "lib*/dylib.lib")
set(PKG_CMAKE_ARGS
    -DDYLIB_BUILD_TESTS=OFF
    -DDYLIB_WARNING_AS_ERRORS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/martin-olivier/dylib/archive/refs/tags/v3.0.1.tar.gz")

function(pkg_dylib_declare)
    if(TARGET dylib::dylib)
        return()
    endif()

    find_path(_DYLIB_INCLUDE_DIR dylib.hpp
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_DYLIB_LIBRARY NAMES dylib
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _DYLIB_INCLUDE_DIR OR NOT _DYLIB_LIBRARY)
        message(FATAL_ERROR
            "pkg_dylib_declare: dylib not found under ${PKG_PREFIX}\n"
            "  include: ${_DYLIB_INCLUDE_DIR}\n"
            "  library: ${_DYLIB_LIBRARY}\n"
            "  dylib v3 is a compiled library: if this cache was populated by the old\n"
            "  header-only recipe, delete ${PKG_PREFIX} and configure again")
    endif()

    add_library(dylib::dylib UNKNOWN IMPORTED GLOBAL)
    set_target_properties(dylib::dylib PROPERTIES
        IMPORTED_LOCATION "${_DYLIB_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_DYLIB_INCLUDE_DIR}")

    if(UNIX)
        set_property(TARGET dylib::dylib APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES "${CMAKE_DL_LIBS}")
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/dylib*.dll")
endfunction()
