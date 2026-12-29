# Imath: 2D/3D vector and matrix math used by OpenEXR
# (https://github.com/AcademySoftwareFoundation/Imath)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS imath::imath)
set(PKG_VERSION "3.1.9")
set(PKG_LOCATE_HEADER "include/Imath/ImathVec.h")
set(PKG_LOCATE_GLOBS "lib*/libImath*.*" "lib*/Imath*.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DBUILD_TESTING=OFF
    -DIMATH_BUILD_TESTS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/AcademySoftwareFoundation/Imath/archive/refs/tags/v3.1.9.tar.gz")

function(pkg_imath_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/Imath/ImathConfig.h"
        "IMATH_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/Imath/ImathConfig.h"
        "IMATH_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/Imath/ImathConfig.h"
        "IMATH_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_imath_declare)
    if(TARGET imath::imath)
        return()
    endif()

    find_path(_IMATH_INCLUDE_DIR Imath/ImathVec.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_IMATH_LIBRARY NAMES Imath-3_1 Imath imath
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _IMATH_INCLUDE_DIR OR NOT _IMATH_LIBRARY)
        message(FATAL_ERROR
            "pkg_imath_declare: Imath not found under ${PKG_PREFIX}\n"
            "  include: ${_IMATH_INCLUDE_DIR}\n"
            "  library: ${_IMATH_LIBRARY}")
    endif()

    add_library(imath::imath UNKNOWN IMPORTED GLOBAL)
    set_target_properties(imath::imath PROPERTIES
        IMPORTED_LOCATION "${_IMATH_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_IMATH_INCLUDE_DIR}")

    pkg_imath_version("${PKG_PREFIX}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/Imath*.dll")
endfunction()
