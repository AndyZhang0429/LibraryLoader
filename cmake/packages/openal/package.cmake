# OpenAL Soft: 3D audio API implementation (https://github.com/kcat/openal-soft)
# Built as a static library; the headers are the standard OpenAL 1.1 API.

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS OpenAL::OpenAL)
set(PKG_VERSION "1.24.0")
set(PKG_LOCATE_HEADER "include/AL/al.h")
set(PKG_LOCATE_GLOBS
    "lib*/libOpenAL.*" "lib*/OpenAL.lib" "lib*/OpenAL32.lib")
set(PKG_CMAKE_ARGS
    -DLIBTYPE=STATIC
    -DALSOFT_EXAMPLES=OFF
    -DALSOFT_UTILS=OFF
    -DALSOFT_TESTS=OFF
    -DALSOFT_INSTALL=ON
    -DBUILD_SHARED_LIBS=OFF)
set(PKG_URLS
    "https://github.com/kcat/openal-soft/archive/refs/tags/1.24.0.tar.gz")

function(pkg_openal_declare)
    if(TARGET OpenAL::OpenAL)
        return()
    endif()

    find_path(_OPENAL_INCLUDE_DIR AL/al.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_OPENAL_LIBRARY NAMES OpenAL openal OpenAL32
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _OPENAL_INCLUDE_DIR OR NOT _OPENAL_LIBRARY)
        message(FATAL_ERROR
            "pkg_openal_declare: OpenAL not found under ${PKG_PREFIX}\n"
            "  include: ${_OPENAL_INCLUDE_DIR}\n"
            "  library: ${_OPENAL_LIBRARY}")
    endif()

    add_library(OpenAL::OpenAL UNKNOWN IMPORTED GLOBAL)
    set_target_properties(OpenAL::OpenAL PROPERTIES
        IMPORTED_LOCATION "${_OPENAL_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_OPENAL_INCLUDE_DIR}")

    # A static OpenAL Soft still talks to the platform audio APIs.
    if(WIN32)
        set_property(TARGET OpenAL::OpenAL APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES "winmm;ole32")
    endif()

    # The OpenAL headers carry no library version, so cached/downloaded installs
    # report PKG_VERSION; local installs need NONE bounds.
    register_package_dlls(
        "${PKG_PREFIX}/bin/OpenAL32.dll"
        "${PKG_PREFIX}/bin/*openal*.dll")
endfunction()
