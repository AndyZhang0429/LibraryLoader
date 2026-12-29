# ImGuizmo: 3D manipulation gizmo for Dear ImGui
# (https://github.com/CedricGuillemet/ImGuizmo)
# Source-only upstream (ImGuizmo.h + ImGuizmo.cpp), so the loader precompiles it
# like imgui: the built library lands in the cache and an imported target is
# declared. It depends on the imgui package for the headers.

set(PKG_DEPENDS imgui)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_CMAKE_TEMPLATE "${CMAKE_CURRENT_LIST_DIR}/CMakeLists.in")
set(PKG_TARGETS imguizmo::imguizmo)
set(PKG_LOCATE_HEADER "include/ImGuizmo.h")
set(PKG_LOCATE_GLOBS "lib*/libimguizmo.*" "lib*/imguizmo.lib")
set(PKG_SOURCE_URLS
    "https://github.com/CedricGuillemet/ImGuizmo/archive/refs/heads/master.tar.gz")

# The build needs the imgui headers, not just its imported target.
get_property(_imguizmo_imgui GLOBAL PROPERTY LOADER_PACKAGE_PREFIX_imgui)
if(_imguizmo_imgui)
    list(APPEND PKG_CMAKE_ARGS "-DIMGUI_INCLUDE_DIR=${_imguizmo_imgui}/include")
endif()

function(pkg_imguizmo_declare)
    if(TARGET imguizmo::imguizmo)
        return()
    endif()

    find_path(_IMGUIZMO_INCLUDE_DIR ImGuizmo.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_IMGUIZMO_LIBRARY NAMES imguizmo
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _IMGUIZMO_INCLUDE_DIR OR NOT _IMGUIZMO_LIBRARY)
        message(FATAL_ERROR
            "pkg_imguizmo_declare: ImGuizmo not found under ${PKG_PREFIX}\n"
            "  include: ${_IMGUIZMO_INCLUDE_DIR}\n"
            "  library: ${_IMGUIZMO_LIBRARY}")
    endif()

    add_library(imguizmo::imguizmo STATIC IMPORTED GLOBAL)
    set_target_properties(imguizmo::imguizmo PROPERTIES
        IMPORTED_LOCATION "${_IMGUIZMO_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_IMGUIZMO_INCLUDE_DIR}")

    # ImGuizmo.h includes imgui.h, so consumers need the imgui target too.
    if(TARGET imgui::imgui)
        set_property(TARGET imguizmo::imguizmo APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES imgui::imgui)
    endif()

    message(STATUS "load_package(imguizmo): ${_IMGUIZMO_LIBRARY}")
endfunction()
