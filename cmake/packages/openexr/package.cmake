# OpenEXR: high dynamic range image format
# (https://github.com/AcademySoftwareFoundation/openexr)

set(PKG_DEPENDS imath)
set(PKG_DOWNLOAD_TIMEOUT 1800)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS openexr::openexr)
set(PKG_VERSION "3.3.2")
set(PKG_LOCATE_HEADER "include/OpenEXR/ImfRgba.h")
set(PKG_LOCATE_GLOBS "lib*/libOpenEXR*.*" "lib*/OpenEXR*.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DBUILD_TESTING=OFF
    -DOPENEXR_BUILD_TOOLS=OFF
    -DOPENEXR_BUILD_EXAMPLES=OFF
    -DOPENEXR_BUILD_TESTS=OFF
    -DOPENEXR_INSTALL=ON)

get_property(_openexr_imath GLOBAL PROPERTY LOADER_PACKAGE_PREFIX_imath)
if(_openexr_imath)
    list(APPEND PKG_CMAKE_ARGS "-DCMAKE_PREFIX_PATH=${_openexr_imath}")
endif()

set(PKG_SOURCE_URLS
    "https://github.com/AcademySoftwareFoundation/openexr/archive/refs/tags/v3.3.2.tar.gz")

function(pkg_openexr_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/OpenEXR/OpenEXRConfig.h"
        "OPENEXR_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/OpenEXR/OpenEXRConfig.h"
        "OPENEXR_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/OpenEXR/OpenEXRConfig.h"
        "OPENEXR_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_openexr_declare)
    if(TARGET openexr::openexr)
        return()
    endif()

    find_path(_OPENEXR_INCLUDE_DIR OpenEXR/ImfRgba.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    set(_libraries "")
    foreach(_name IN ITEMS OpenEXR-3_3 OpenEXRCore-3_3 Iex-3_3 IlmThread-3_3 OpenEXRUtil-3_3)
        find_library(_OPENEXR_${_name} NAMES "${_name}"
            HINTS "${PKG_PREFIX}"
            PATH_SUFFIXES lib lib64)
        if(_OPENEXR_${_name})
            list(APPEND _libraries "${_OPENEXR_${_name}}")
        endif()
    endforeach()

    if(NOT _OPENEXR_INCLUDE_DIR OR NOT _libraries)
        message(FATAL_ERROR
            "pkg_openexr_declare: OpenEXR not found under ${PKG_PREFIX}\n"
            "  include: ${_OPENEXR_INCLUDE_DIR}")
    endif()

    add_library(openexr::openexr UNKNOWN IMPORTED GLOBAL)
    set_target_properties(openexr::openexr PROPERTIES
        IMPORTED_LOCATION "${_OPENEXR_OpenEXR-3_3}"
        INTERFACE_INCLUDE_DIRECTORIES "${_OPENEXR_INCLUDE_DIR}")

    list(REMOVE_ITEM _libraries "${_OPENEXR_OpenEXR-3_3}")
    if(_libraries)
        set_property(TARGET openexr::openexr APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES "${_libraries}")
    endif()

    pkg_openexr_version("${PKG_PREFIX}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/OpenEXR*.dll" "${PKG_PREFIX}/bin/Iex*.dll")
endfunction()
