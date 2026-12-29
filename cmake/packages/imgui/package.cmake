# Dear ImGui: immediate-mode GUI (https://github.com/ocornut/imgui)
# ImGui has no build system of its own, so the loader compiles it into a static
# library while installing the package (precompiled into the cache) and declares
# the usual imported target. Backend headers and sources are installed under
# <prefix>/imgui/backends; the application compiles the backend .cpp files it
# actually uses (imgui_impl_glfw.cpp, ...).
#
# Release tag by default; -DIMGUI_DOCKING=ON switches to the docking branch and
# -DIMGUI_SOURCE_VERSION=<tag> selects another release.

if(NOT DEFINED IMGUI_SOURCE_VERSION)
    set(IMGUI_SOURCE_VERSION "1.91.5" CACHE STRING "ImGui release tag to download")
endif()
if(NOT DEFINED IMGUI_DOCKING)
    set(IMGUI_DOCKING OFF CACHE BOOL "Use the ImGui docking branch instead of a release tag")
endif()

set(PKG_BUILD_SYSTEM cmake)
set(PKG_CMAKE_TEMPLATE "${CMAKE_CURRENT_LIST_DIR}/CMakeLists.in")
set(PKG_TARGETS imgui::imgui)
set(PKG_LOCATE_HEADER "include/imgui.h")
set(PKG_LOCATE_GLOBS "lib*/libimgui.*" "lib*/imgui.lib")

if(IMGUI_DOCKING)
    # The docking branch is a moving target; its version comes from imgui.h.
    set(PKG_VERSION "")
    set(PKG_SOURCE_URLS
        "https://github.com/ocornut/imgui/archive/refs/heads/docking.tar.gz")
else()
    set(PKG_VERSION "${IMGUI_SOURCE_VERSION}")
    set(PKG_SOURCE_URLS
        "https://github.com/ocornut/imgui/archive/refs/tags/v${IMGUI_SOURCE_VERSION}.tar.gz")
endif()

function(pkg_imgui_version root out)
    set(${out} "" PARENT_SCOPE)
    # The docking branch has a trailing " WIP" in the same string.
    _loader_version_from_file("${root}/include/imgui.h"
        "IMGUI_VERSION[ \t]+\"([0-9]+\\.[0-9]+\\.[0-9]+)" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_imgui_declare)
    if(TARGET imgui::imgui)
        return()
    endif()

    find_path(_IMGUI_INCLUDE_DIR imgui.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_IMGUI_LIBRARY NAMES imgui
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _IMGUI_INCLUDE_DIR OR NOT _IMGUI_LIBRARY)
        message(FATAL_ERROR
            "pkg_imgui_declare: imgui not found under ${PKG_PREFIX}\n"
            "  include: ${_IMGUI_INCLUDE_DIR}\n"
            "  library: ${_IMGUI_LIBRARY}")
    endif()

    add_library(imgui::imgui STATIC IMPORTED GLOBAL)
    set_target_properties(imgui::imgui PROPERTIES
        IMPORTED_LOCATION "${_IMGUI_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_IMGUI_INCLUDE_DIR}")

    # Backend headers and sources are available for applications that use a
    # platform/renderer backend.
    set(_backends "${PKG_PREFIX}/imgui/backends")
    if(IS_DIRECTORY "${_backends}")
        set_property(GLOBAL PROPERTY "LOADER_PACKAGE_SOURCE_DIR_imgui" "${_backends}")
    endif()

    _loader_version_from_file("${_IMGUI_INCLUDE_DIR}/imgui.h"
        "IMGUI_VERSION[ \t]+\"([0-9]+\\.[0-9]+\\.[0-9]+)" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()

    message(STATUS "load_package(imgui): ${_IMGUI_LIBRARY}")
endfunction()
