# Dear ImGui: immediate-mode GUI, header + sources used directly by the app
# (https://github.com/ocornut/imgui)
#
# Header-only package: the archive is installed as headers, the application
# compiles imgui.cpp itself. Runtime backends are under include/backends.

set(PKG_METHOD headers)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_TARGETS imgui::imgui)
set(PKG_VERSION "1.91.5")
set(PKG_LOCATE_HEADER "include/imgui.h")
set(PKG_HEADERS
    "imgui.h"
    "imconfig.h"
    "imgui_internal.h"
    "imstb_rectpack.h"
    "imstb_textedit.h"
    "imstb_truetype.h"
    "backends=include/backends"
    "misc=include/misc")
set(PKG_URLS
    "https://github.com/ocornut/imgui/archive/refs/tags/v1.91.5.tar.gz")

function(pkg_imgui_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/imgui.h"
        "IMGUI_VERSION[ \t]+\"([0-9.]+)\"" _version)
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

    if(NOT _IMGUI_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_imgui_declare: imgui.h not found under ${PKG_PREFIX}")
    endif()

    add_library(imgui::imgui INTERFACE IMPORTED GLOBAL)
    set_target_properties(imgui::imgui PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_IMGUI_INCLUDE_DIR}")

    _loader_version_from_file("${_IMGUI_INCLUDE_DIR}/imgui.h"
        "IMGUI_VERSION[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()
endfunction()
