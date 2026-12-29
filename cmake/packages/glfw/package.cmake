# GLFW: window, context and input handling for OpenGL/Vulkan
# (https://www.glfw.org/)

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS glfw::glfw)
set(PKG_VERSION "3.4")
set(PKG_LOCATE_HEADER "include/GLFW/glfw3.h")
set(PKG_LOCATE_GLOBS "lib*/libglfw3.*" "lib*/glfw3.lib")
set(PKG_CMAKE_ARGS
    -DGLFW_BUILD_EXAMPLES=OFF
    -DGLFW_BUILD_TESTS=OFF
    -DGLFW_BUILD_DOCS=OFF
    -DBUILD_SHARED_LIBS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/glfw/glfw/archive/refs/tags/3.4.tar.gz")

function(pkg_glfw_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/GLFW/glfw3.h"
        "GLFW_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/GLFW/glfw3.h"
        "GLFW_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/GLFW/glfw3.h"
        "GLFW_VERSION_REVISION[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_glfw_declare)
    if(TARGET glfw::glfw)
        return()
    endif()

    find_path(_GLFW_INCLUDE_DIR GLFW/glfw3.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_GLFW_LIBRARY NAMES glfw3 glfw
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _GLFW_INCLUDE_DIR OR NOT _GLFW_LIBRARY)
        message(FATAL_ERROR
            "pkg_glfw_declare: GLFW not found under ${PKG_PREFIX}\n"
            "  include: ${_GLFW_INCLUDE_DIR}\n"
            "  library: ${_GLFW_LIBRARY}")
    endif()

    add_library(glfw::glfw UNKNOWN IMPORTED GLOBAL)
    set_target_properties(glfw::glfw PROPERTIES
        IMPORTED_LOCATION "${_GLFW_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_GLFW_INCLUDE_DIR}")

    if(WIN32)
        set_property(TARGET glfw::glfw APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES "gdi32;user32;shell32")
    endif()

    _loader_version_from_file("${_GLFW_INCLUDE_DIR}/GLFW/glfw3.h"
        "GLFW_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_GLFW_INCLUDE_DIR}/GLFW/glfw3.h"
        "GLFW_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_GLFW_INCLUDE_DIR}/GLFW/glfw3.h"
        "GLFW_VERSION_REVISION[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/glfw3*.dll")
endfunction()
