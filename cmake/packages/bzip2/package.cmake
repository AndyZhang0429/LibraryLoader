# bzip2: .bz2 compression (https://sourceware.org/bzip2/)
# Upstream has no CMake project and an install target that assumes a POSIX
# environment, so this package is local only (MSYS2/vcpkg or a manual build).

set(PKG_AUTO_DOWNLOAD OFF)
set(PKG_VERSION "1.0.8")
set(PKG_LOCATE_HEADER "include/bzlib.h")
set(PKG_LOCATE_GLOBS "lib*/libbz2.*" "lib*/bz2.lib")

# The version lives either in a BZ_VERSION macro or in the header comment
# ("bzip2/libbzip2 version 1.0.8 of 13 July 2019"), depending on the package.
function(_pkg_bzip2_version_from_header include_dir out)
    set(_version "")
    _loader_version_from_file("${include_dir}/bzlib.h"
        "BZ_VERSION[ \t]+\"([0-9]+\\.[0-9]+\\.[0-9]+)" _version)
    if("${_version}" STREQUAL "")
        _loader_version_from_file("${include_dir}/bzlib.h"
            "bzip2/libbzip2 version[ \t]+([0-9]+\\.[0-9]+\\.[0-9]+)" _version)
    endif()
    set(${out} "${_version}" PARENT_SCOPE)
endfunction()

function(pkg_bzip2_version root out)
    _pkg_bzip2_version_from_header("${root}/include" _version)
    set(${out} "${_version}" PARENT_SCOPE)
endfunction()

function(pkg_bzip2_declare)
    if(TARGET bzip2::bz2)
        return()
    endif()

    find_path(_BZ2_INCLUDE_DIR bzlib.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_BZ2_LIBRARY NAMES bz2 libbz2
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _BZ2_INCLUDE_DIR OR NOT _BZ2_LIBRARY)
        message(FATAL_ERROR
            "pkg_bzip2_declare: bzip2 not found under ${PKG_PREFIX}\n"
            "  include: ${_BZ2_INCLUDE_DIR}\n"
            "  library: ${_BZ2_LIBRARY}")
    endif()

    add_library(bzip2::bz2 UNKNOWN IMPORTED GLOBAL)
    set_target_properties(bzip2::bz2 PROPERTIES
        IMPORTED_LOCATION "${_BZ2_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_BZ2_INCLUDE_DIR}")

    _pkg_bzip2_version_from_header("${_BZ2_INCLUDE_DIR}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/libbz2*.dll" "${PKG_PREFIX}/bin/bz2*.dll")
endfunction()
