# GLM: OpenGL Mathematics, header only (https://github.com/g-truc/glm)

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS glm::glm)
set(PKG_VERSION "1.0.1")
set(PKG_LOCATE_HEADER "include/glm/glm.hpp")
set(PKG_CMAKE_ARGS
    -DGLM_BUILD_TESTS=OFF
    -DGLM_BUILD_INSTALL=ON)
set(PKG_SOURCE_URLS
    "https://github.com/g-truc/glm/archive/refs/tags/1.0.1.tar.gz")

function(pkg_glm_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/glm/detail/setup.hpp"
        "GLM_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/glm/detail/setup.hpp"
        "GLM_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/glm/detail/setup.hpp"
        "GLM_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_glm_declare)
    if(TARGET glm::glm)
        return()
    endif()

    find_path(_GLM_INCLUDE_DIR glm/glm.hpp
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _GLM_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_glm_declare: glm/glm.hpp not found under ${PKG_PREFIX}")
    endif()

    add_library(glm::glm INTERFACE IMPORTED GLOBAL)
    set_target_properties(glm::glm PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_GLM_INCLUDE_DIR}")

    _loader_version_from_file("${_GLM_INCLUDE_DIR}/glm/detail/setup.hpp"
        "GLM_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_GLM_INCLUDE_DIR}/glm/detail/setup.hpp"
        "GLM_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_GLM_INCLUDE_DIR}/glm/detail/setup.hpp"
        "GLM_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()
