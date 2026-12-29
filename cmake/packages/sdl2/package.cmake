# SDL2: cross-platform window, input and audio layer (https://libsdl.org/)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS SDL2::SDL2)
set(PKG_VERSION "2.30.9")
set(PKG_LOCATE_HEADER "include/SDL2/SDL.h")
set(PKG_LOCATE_GLOBS "lib*/libSDL2.*" "lib*/SDL2.lib" "lib*/SDL2-static.lib")
set(PKG_CMAKE_ARGS
    -DSDL_SHARED=OFF
    -DSDL_STATIC=ON
    -DSDL_TEST=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/libsdl-org/SDL/releases/download/release-2.30.9/SDL2-2.30.9.tar.gz")

function(pkg_sdl2_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/SDL2/SDL_version.h"
        "SDL_MAJOR_VERSION[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/SDL2/SDL_version.h"
        "SDL_MINOR_VERSION[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/SDL2/SDL_version.h"
        "SDL_PATCHLEVEL[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_sdl2_declare)
    if(TARGET SDL2::SDL2)
        return()
    endif()

    find_path(_SDL_INCLUDE_DIR SDL.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include/SDL2 include)
    find_library(_SDL_LIBRARY NAMES SDL2-static SDL2 SDL
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _SDL_INCLUDE_DIR OR NOT _SDL_LIBRARY)
        message(FATAL_ERROR
            "pkg_sdl2_declare: SDL2 not found under ${PKG_PREFIX}\n"
            "  include: ${_SDL_INCLUDE_DIR}\n"
            "  library: ${_SDL_LIBRARY}")
    endif()

    add_library(SDL2::SDL2 UNKNOWN IMPORTED GLOBAL)
    set_target_properties(SDL2::SDL2 PROPERTIES
        IMPORTED_LOCATION "${_SDL_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_SDL_INCLUDE_DIR}")

    if(WIN32)
        set_property(TARGET SDL2::SDL2 APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES
            "mingw32;user32;gdi32;winmm;imm32;ole32;oleaut32;version;uuid;advapi32;setupapi;shell32")
    endif()

    _loader_version_from_file("${_SDL_INCLUDE_DIR}/SDL_version.h"
        "SDL_MAJOR_VERSION[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_SDL_INCLUDE_DIR}/SDL_version.h"
        "SDL_MINOR_VERSION[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_SDL_INCLUDE_DIR}/SDL_version.h"
        "SDL_PATCHLEVEL[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/SDL2.dll")
endfunction()
