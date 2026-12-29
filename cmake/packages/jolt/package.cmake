# Jolt Physics: modern rigid body physics (https://github.com/jrouwe/JoltPhysics)

set(PKG_DOWNLOAD_TIMEOUT 1200)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS jolt::jolt)
set(PKG_VERSION "5.2.0")
set(PKG_LOCATE_HEADER "include/Jolt/Jolt.h")
set(PKG_LOCATE_GLOBS "lib*/libJolt.*" "lib*/Jolt.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DTARGET_SAMPLES=OFF
    -DTARGET_VIEWER=OFF
    -DTARGET_UNIT_TESTS=OFF
    -DTARGET_PERFORMANCE_TEST=OFF
    -DINTERPROCEDURAL_OPTIMIZATION=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/jrouwe/JoltPhysics/archive/refs/tags/v5.2.0.tar.gz")

function(pkg_jolt_declare)
    if(TARGET jolt::jolt)
        return()
    endif()

    find_path(_JOLT_INCLUDE_DIR Jolt/Jolt.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_JOLT_LIBRARY NAMES Jolt jolt
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _JOLT_INCLUDE_DIR OR NOT _JOLT_LIBRARY)
        message(FATAL_ERROR
            "pkg_jolt_declare: Jolt not found under ${PKG_PREFIX}\n"
            "  include: ${_JOLT_INCLUDE_DIR}\n"
            "  library: ${_JOLT_LIBRARY}")
    endif()

    add_library(jolt::jolt UNKNOWN IMPORTED GLOBAL)
    set_target_properties(jolt::jolt PROPERTIES
        IMPORTED_LOCATION "${_JOLT_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_JOLT_INCLUDE_DIR}")

    register_package_dlls("${PKG_PREFIX}/bin/Jolt*.dll")
endfunction()
