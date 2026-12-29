# Bullet3: collision detection and rigid body dynamics
# (https://github.com/bulletphysics/bullet3)

set(PKG_DOWNLOAD_TIMEOUT 1800)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS "bullet3::bullet3")
set(PKG_VERSION "3.25")
set(PKG_LOCATE_HEADER "include/bullet/btBulletDynamicsCommon.h")
set(PKG_LOCATE_GLOBS "lib*/libBulletDynamics.*" "lib*/BulletDynamics.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DBUILD_BULLET2_DEMOS=OFF
    -DBUILD_OPENGL3_DEMOS=OFF
    -DBUILD_CPU_DEMOS=OFF
    -DBUILD_UNIT_TESTS=OFF
    -DBUILD_CLSOCKET=OFF
    -DBUILD_ENET=OFF
    -DINSTALL_LIBS=ON)
set(PKG_SOURCE_URLS
    "https://github.com/bulletphysics/bullet3/archive/refs/tags/3.25.tar.gz")

function(pkg_bullet3_declare)
    if(TARGET bullet3::bullet3)
        return()
    endif()

    find_path(_BULLET_INCLUDE_DIR bullet/btBulletDynamicsCommon.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    set(_libraries "")
    foreach(_name IN ITEMS BulletDynamics BulletCollision LinearMath BulletSoftBody)
        find_library(_BULLET_${_name} NAMES "${_name}"
            HINTS "${PKG_PREFIX}"
            PATH_SUFFIXES lib lib64)
        if(_BULLET_${_name})
            add_library("bullet3::${_name}" UNKNOWN IMPORTED GLOBAL)
            set_target_properties("bullet3::${_name}" PROPERTIES
                IMPORTED_LOCATION "${_BULLET_${_name}}"
                INTERFACE_INCLUDE_DIRECTORIES "${_BULLET_INCLUDE_DIR}")
            list(APPEND _libraries "bullet3::${_name}")
        endif()
    endforeach()

    if(NOT _BULLET_INCLUDE_DIR OR NOT _libraries)
        message(FATAL_ERROR
            "pkg_bullet3_declare: Bullet3 not found under ${PKG_PREFIX}\n"
            "  include: ${_BULLET_INCLUDE_DIR}")
    endif()

    add_library(bullet3::bullet3 INTERFACE IMPORTED GLOBAL)
    set_target_properties(bullet3::bullet3 PROPERTIES
        INTERFACE_LINK_LIBRARIES "${_libraries}")

    register_package_dlls("${PKG_PREFIX}/bin/Bullet*.dll")
endfunction()
