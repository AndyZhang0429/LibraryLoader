# OpenCV: computer vision library (https://opencv.org/)
# Official Windows packages are self-extracting executables, so this package is
# local/SDK only: install it with vcpkg, conda or the official installer and let
# the picker (or library-loader.json) point at the OpenCV root.
#
# Components are imported from OPENCV_COMPONENTS (core;imgproc;imgcodecs by
# default) and map to the imported targets OpenCV creates (opencv_core, ...):
#   -DOPENCV_COMPONENTS="core;imgproc;imgcodecs;videoio;dnn"

set(PKG_AUTO_DOWNLOAD OFF)
set(PKG_VERSION "")
set(PKG_SEARCH_ROOTS
    "$ENV{OpenCV_DIR}"
    "C:/opencv"
    "D:/opencv")
set(PKG_LOCATE_HEADER "include/opencv4/opencv2/core.hpp")
set(PKG_LOCATE_GLOBS
    "lib/cmake/opencv4/OpenCVConfig.cmake"
    "cmake/OpenCVConfig.cmake"
    "OpenCVConfig.cmake")

if(NOT DEFINED OPENCV_COMPONENTS)
    set(OPENCV_COMPONENTS "core;imgproc;imgcodecs" CACHE STRING
        "OpenCV components imported by load_package(opencv)")
endif()

function(pkg_opencv_declare)
    if(TARGET opencv_core)
        return()
    endif()

    # OpenCV installs its CMake package at different depths depending on the
    # distribution: lib/cmake/opencv4 (vcpkg, Linux), cmake/ (Windows package),
    # or the root for a hand-made build.
    set(_configs "")
    foreach(_relative IN ITEMS
            "lib/cmake/opencv4/OpenCVConfig.cmake"
            "cmake/OpenCVConfig.cmake"
            "OpenCVConfig.cmake"
            "lib/cmake/OpenCVConfig.cmake")
        if(EXISTS "${PKG_PREFIX}/${_relative}")
            list(APPEND _configs "${PKG_PREFIX}/${_relative}")
        endif()
    endforeach()

    foreach(_config IN LISTS _configs)
        get_filename_component(_dir "${_config}" DIRECTORY)
        set(OpenCV_DIR "${_dir}" CACHE PATH "OpenCV CMake package directory" FORCE)
        find_package(OpenCV CONFIG QUIET COMPONENTS ${OPENCV_COMPONENTS})
        if(OpenCV_FOUND)
            break()
        endif()
    endforeach()

    if(NOT OpenCV_FOUND)
        message(FATAL_ERROR
            "pkg_opencv_declare: OpenCV was not found under ${PKG_PREFIX}\n"
            "  looked for OpenCVConfig.cmake in lib/cmake/opencv4, cmake/ and the root\n"
            "  update the opencv path in ${PACKAGE_CONFIG_FILE}")
    endif()

    set(_targets "")
    foreach(_component IN LISTS OPENCV_COMPONENTS)
        if(NOT TARGET "opencv_${_component}")
            message(FATAL_ERROR
                "pkg_opencv_declare: imported target opencv_${_component} is missing\n"
                "  OpenCV_DIR: ${OpenCV_DIR}")
        endif()
        list(APPEND _targets "opencv_${_component}")
    endforeach()

    set(PKG_TARGETS "${_targets}" PARENT_SCOPE)
    if(OpenCV_VERSION)
        set(PKG_RESOLVED_VERSION "${OpenCV_VERSION}" PARENT_SCOPE)
    endif()

    register_package_dlls(
        "${PKG_PREFIX}/bin/opencv*.dll"
        "${PKG_PREFIX}/x64/vc*/bin/opencv*.dll")
endfunction()
