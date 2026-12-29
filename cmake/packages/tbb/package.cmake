# oneTBB: oneAPI Threading Building Blocks (https://github.com/uxlfoundation/oneTBB)

set(PKG_DOWNLOAD_TIMEOUT 1200)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS tbb::tbb)
set(PKG_VERSION "2021.13.0")
set(PKG_LOCATE_HEADER "include/oneapi/tbb.h")
set(PKG_LOCATE_GLOBS "lib*/libtbb12.*" "lib*/libtbb.*" "lib*/tbb12.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DTBB_TEST=OFF
    -DTBB_EXAMPLES=OFF
    -DTBB_STRICT=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/uxlfoundation/oneTBB/archive/refs/tags/v2021.13.0.tar.gz")

function(pkg_tbb_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/oneapi/tbb/version.h"
        "TBB_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/oneapi/tbb/version.h"
        "TBB_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "")
        set(${out} "${_major}.${_minor}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_tbb_declare)
    if(TARGET tbb::tbb)
        return()
    endif()

    find_path(_TBB_INCLUDE_DIR oneapi/tbb.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_TBB_LIBRARY NAMES tbb12 tbb
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _TBB_INCLUDE_DIR OR NOT _TBB_LIBRARY)
        message(FATAL_ERROR
            "pkg_tbb_declare: oneTBB not found under ${PKG_PREFIX}\n"
            "  include: ${_TBB_INCLUDE_DIR}\n"
            "  library: ${_TBB_LIBRARY}")
    endif()

    add_library(tbb::tbb UNKNOWN IMPORTED GLOBAL)
    set_target_properties(tbb::tbb PROPERTIES
        IMPORTED_LOCATION "${_TBB_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_TBB_INCLUDE_DIR}")

    if(WIN32)
        set_property(TARGET tbb::tbb APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES "user32")
    endif()

    pkg_tbb_version("${PKG_PREFIX}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/tbb*.dll")
endfunction()
