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
set(PKG_SOURCE_URLS
    "https://github.com/kcat/openal-soft/archive/refs/tags/1.24.0.tar.gz")

function(pkg_openal_declare)
    if(TARGET OpenAL::OpenAL)
        set(PKG_TARGETS OpenAL::OpenAL PARENT_SCOPE)
        return()
    endif()

    # 1) OpenAL Soft installs a CMake package (lib/cmake/OpenAL). Its
    #    OpenAL::OpenAL target knows the include directories, whether the
    #    library is static (AL_LIBTYPE_STATIC for the headers; otherwise the AL
    #    headers declare __imp_al* symbols a static library does not provide)
    #    and which platform libraries the Windows backends need (winmm, avrt,
    #    ...). Use it when the install provides one.
    set(_openal_config "")
    foreach(_dir IN ITEMS
            "${PKG_PREFIX}/lib/cmake/OpenAL"
            "${PKG_PREFIX}/lib64/cmake/OpenAL"
            "${PKG_PREFIX}/share/cmake/OpenAL")
        if(EXISTS "${_dir}/OpenALConfig.cmake")
            set(_openal_config "${_dir}")
            break()
        endif()
    endforeach()
    if(_openal_config)
        set(OpenAL_DIR "${_openal_config}" CACHE PATH
            "OpenAL CMake package directory" FORCE)
        find_package(OpenAL CONFIG QUIET)
    endif()

    if(TARGET OpenAL::OpenAL)
        set(PKG_TARGETS OpenAL::OpenAL PARENT_SCOPE)
        set(_openal_version "${OPENAL_VERSION_STRING}")
        if(NOT _openal_version)
            set(_openal_version "${OpenAL_VERSION_STRING}")
        endif()
        if(NOT _openal_version)
            set(_openal_version "${OpenAL_VERSION}")
        endif()
        if(_openal_version)
            set(PKG_RESOLVED_VERSION "${_openal_version}" PARENT_SCOPE)
        endif()
        register_package_dlls(
            "${PKG_PREFIX}/bin/OpenAL32.dll"
            "${PKG_PREFIX}/bin/OpenAL.dll"
            "${PKG_PREFIX}/bin/*openal*.dll")
        message(STATUS "load_package(openal): CMake package OpenAL (${_openal_version})")
        return()
    endif()

    # 2) Older installs without the CMake package: import the headers and
    #    library directly and carry what the headers and the Windows backends
    #    need on the target.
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
            INTERFACE_LINK_LIBRARIES "winmm;ole32;avrt")
        # A static OpenAL Soft needs AL_LIBTYPE_STATIC for its consumers;
        # otherwise the AL headers declare the API as dllimport (__imp_al*).
        if(_OPENAL_LIBRARY MATCHES "\\.a$" AND NOT _OPENAL_LIBRARY MATCHES "\\.dll\\.a$")
            set_property(TARGET OpenAL::OpenAL APPEND PROPERTY
                INTERFACE_COMPILE_DEFINITIONS "AL_LIBTYPE_STATIC")
        endif()
    endif()

    # The manual import carries no library version: cached/downloaded installs
    # report PKG_VERSION and local installs without a CMake package need NONE
    # bounds (the CMake package path above reports OPENAL_VERSION_STRING).
    register_package_dlls(
        "${PKG_PREFIX}/bin/OpenAL32.dll"
        "${PKG_PREFIX}/bin/*openal*.dll")
endfunction()
