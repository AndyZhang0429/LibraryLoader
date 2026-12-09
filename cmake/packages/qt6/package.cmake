# Qt 6: application framework (https://www.qt.io/)
# Qt has no plain downloadable archive: it is installed with the official online
# installer, so this package is local/SDK only (like vulkan). When nothing is
# found, ask_package_path() shows the picker for the Qt kit root
# (the directory that contains bin/, include/ and lib/), or the path can be
# pinned in library-loader.json.
#
# Components are imported from QT6_COMPONENTS (Core;Gui;Widgets by default):
#   -DQT6_COMPONENTS="Core;Gui;Widgets;Network"
#
# Notes:
#   - Qt and the compiler must be ABI compatible (a MinGW Qt needs a compatible
#     MinGW toolchain, an MSVC Qt needs that MSVC version).
#   - Runtime plugins (platforms/, imageformats/, ...) are not covered by
#     register_package_dlls(); deploy them with windeployqt from the kit's bin/.

set(PKG_AUTO_DOWNLOAD OFF)
set(PKG_VERSION "")
set(PKG_SEARCH_ROOTS
    "$ENV{QTDIR}"
    "$ENV{QT_DIR}"
    "${CMAKE_PREFIX_PATH}")
set(PKG_LOCATE_HEADER "include/QtCore/qglobal.h")
set(PKG_LOCATE_GLOBS "lib/cmake/Qt6/Qt6Config.cmake")

if(NOT DEFINED QT6_COMPONENTS)
    set(QT6_COMPONENTS "Core;Gui;Widgets" CACHE STRING
        "Qt6 components imported by load_package(qt6)")
endif()

function(pkg_qt6_declare)
    if(TARGET Qt6::Core)
        return()
    endif()

    if(NOT EXISTS "${PKG_PREFIX}/lib/cmake/Qt6/Qt6Config.cmake")
        message(FATAL_ERROR
            "pkg_qt6_declare: ${PKG_PREFIX} is not a Qt6 kit root\n"
            "  expected lib/cmake/Qt6/Qt6Config.cmake\n"
            "  select the directory that contains bin/, include/ and lib/,\n"
            "  or update the qt6 path in ${PACKAGE_CONFIG_FILE}")
    endif()

    set(Qt6_DIR "${PKG_PREFIX}/lib/cmake/Qt6" CACHE PATH
        "Qt6 CMake package directory" FORCE)
    find_package(Qt6 REQUIRED COMPONENTS ${QT6_COMPONENTS})

    set(_targets "")
    foreach(_component IN LISTS QT6_COMPONENTS)
        if(NOT TARGET "Qt6::${_component}")
            message(FATAL_ERROR
                "pkg_qt6_declare: Qt6::${_component} is not part of ${PKG_PREFIX}\n"
                "  installed components can be checked under lib/cmake/Qt6*/")
        endif()
        list(APPEND _targets "Qt6::${_component}")
    endforeach()

    set(PKG_TARGETS "${_targets}" PARENT_SCOPE)
    if(Qt6Core_VERSION)
        set(PKG_RESOLVED_VERSION "${Qt6Core_VERSION}" PARENT_SCOPE)
    endif()

    register_package_dlls(
        "${PKG_PREFIX}/bin/Qt6*.dll"
        "${PKG_PREFIX}/bin/libEGL.dll"
        "${PKG_PREFIX}/bin/libGLESv2.dll")
endfunction()
