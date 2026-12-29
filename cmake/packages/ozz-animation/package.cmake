# ozz-animation: skeletal animation runtime and tools
# (https://github.com/guillaumeblanc/ozz-animation)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS ozz::ozz)
set(PKG_VERSION "0.16.0")
set(PKG_LOCATE_HEADER "include/ozz/animation/runtime/animation.h")
set(PKG_LOCATE_GLOBS "lib*/libozz_animation.*" "lib*/ozz_animation.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -Dozz_build_tools=OFF
    -Dozz_build_tests=OFF
    -Dozz_build_samples=OFF
    -Dozz_build_howtos=OFF
    -Dozz_build_postfix=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/guillaumeblanc/ozz-animation/archive/refs/tags/v0.16.0.tar.gz")

function(pkg_ozz_animation_declare)
    if(TARGET ozz::ozz)
        return()
    endif()

    find_path(_OZZ_INCLUDE_DIR ozz/animation/runtime/animation.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    set(_libraries "")
    foreach(_name IN ITEMS ozz_animation ozz_base)
        find_library(_OZZ_${_name} NAMES "${_name}"
            HINTS "${PKG_PREFIX}"
            PATH_SUFFIXES lib lib64)
        if(_OZZ_${_name})
            list(APPEND _libraries "${_OZZ_${_name}}")
        endif()
    endforeach()

    if(NOT _OZZ_INCLUDE_DIR OR NOT _libraries)
        message(FATAL_ERROR
            "pkg_ozz_animation_declare: ozz-animation not found under ${PKG_PREFIX}\n"
            "  include: ${_OZZ_INCLUDE_DIR}")
    endif()

    add_library(ozz::animation UNKNOWN IMPORTED GLOBAL)
    set_target_properties(ozz::animation PROPERTIES
        IMPORTED_LOCATION "${_OZZ_ozz_animation}"
        INTERFACE_INCLUDE_DIRECTORIES "${_OZZ_INCLUDE_DIR}")

    add_library(ozz::base UNKNOWN IMPORTED GLOBAL)
    set_target_properties(ozz::base PROPERTIES
        IMPORTED_LOCATION "${_OZZ_ozz_base}"
        INTERFACE_INCLUDE_DIRECTORIES "${_OZZ_INCLUDE_DIR}")

    add_library(ozz::ozz INTERFACE IMPORTED GLOBAL)
    set_target_properties(ozz::ozz PROPERTIES
        INTERFACE_LINK_LIBRARIES "ozz::animation;ozz::base")

    register_package_dlls("${PKG_PREFIX}/bin/ozz*.dll")
endfunction()
