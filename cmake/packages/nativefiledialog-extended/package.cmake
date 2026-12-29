# nativefiledialog-extended: native file dialogs (https://github.com/btzy/nativefiledialog-extended)
# CMake build; on Linux NFD_PORTAL=ON uses xdg-desktop-portal (dbus) instead of
# GTK, on Windows the dialog is native.

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS nfd::nfd)
set(PKG_VERSION "1.3.0")
set(PKG_LOCATE_HEADER "include/nfd.h")
set(PKG_LOCATE_GLOBS "lib*/libnfd.*" "lib*/nfd.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DNFD_BUILD_TESTS=OFF
    -DNFD_PORTAL=ON)
set(PKG_SOURCE_URLS
    "https://github.com/btzy/nativefiledialog-extended/archive/refs/tags/v1.3.0.tar.gz")

function(pkg_nativefiledialog_extended_declare)
    if(TARGET nfd::nfd)
        return()
    endif()

    find_path(_NFD_INCLUDE_DIR nfd.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_NFD_LIBRARY NAMES nfd
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _NFD_INCLUDE_DIR OR NOT _NFD_LIBRARY)
        message(FATAL_ERROR
            "pkg_nativefiledialog_extended_declare: NFD not found under ${PKG_PREFIX}\n"
            "  include: ${_NFD_INCLUDE_DIR}\n"
            "  library: ${_NFD_LIBRARY}")
    endif()

    add_library(nfd::nfd UNKNOWN IMPORTED GLOBAL)
    set_target_properties(nfd::nfd PROPERTIES
        IMPORTED_LOCATION "${_NFD_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_NFD_INCLUDE_DIR}")

    if(WIN32)
        set_property(TARGET nfd::nfd APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES "ole32;uuid;shell32;user32")
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/nfd*.dll")
endfunction()
