# basis_universal: Basis Universal GPU texture transcoder
# (https://github.com/BinomialLLC/basis_universal)
# Upstream has no installable build system, so the transcoder is compiled through
# a recipe-provided CMakeLists template.

set(PKG_BUILD_SYSTEM cmake)
set(PKG_CMAKE_TEMPLATE "${CMAKE_CURRENT_LIST_DIR}/CMakeLists.in")
set(PKG_TARGETS basisu::transcoder)
set(PKG_VERSION "")
set(PKG_LOCATE_HEADER "include/basisu_transcoder.h")
set(PKG_LOCATE_GLOBS "lib*/libbasisu_transcoder.*" "lib*/basisu_transcoder.lib")
set(PKG_SOURCE_URLS
    "https://github.com/BinomialLLC/basis_universal/archive/refs/heads/master.tar.gz")

function(pkg_basisu_declare)
    if(TARGET basisu::transcoder)
        return()
    endif()

    find_path(_BASISU_INCLUDE_DIR basisu_transcoder.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_BASISU_LIBRARY NAMES basisu_transcoder
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _BASISU_INCLUDE_DIR OR NOT _BASISU_LIBRARY)
        message(FATAL_ERROR
            "pkg_basisu_declare: basis_universal not found under ${PKG_PREFIX}\n"
            "  include: ${_BASISU_INCLUDE_DIR}\n"
            "  library: ${_BASISU_LIBRARY}")
    endif()

    add_library(basisu::transcoder UNKNOWN IMPORTED GLOBAL)
    set_target_properties(basisu::transcoder PROPERTIES
        IMPORTED_LOCATION "${_BASISU_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_BASISU_INCLUDE_DIR}")

    register_package_dlls("${PKG_PREFIX}/bin/basisu*.dll")
endfunction()
