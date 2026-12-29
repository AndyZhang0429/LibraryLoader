# libsndfile: audio file reading/writing (https://libsndfile.github.io/libsndfile/)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS sndfile::sndfile)
set(PKG_VERSION "1.2.2")
set(PKG_LOCATE_HEADER "include/sndfile.h")
set(PKG_LOCATE_GLOBS "lib*/libsndfile.*" "lib*/sndfile.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DBUILD_EXAMPLES=OFF
    -DBUILD_TESTING=OFF
    -DENABLE_EXTERNAL_LIBS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/libsndfile/libsndfile/releases/download/1.2.2/libsndfile-1.2.2.tar.xz")

function(pkg_libsndfile_declare)
    if(TARGET sndfile::sndfile)
        return()
    endif()

    find_path(_SNDFILE_INCLUDE_DIR sndfile.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_SNDFILE_LIBRARY NAMES sndfile
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _SNDFILE_INCLUDE_DIR OR NOT _SNDFILE_LIBRARY)
        message(FATAL_ERROR
            "pkg_libsndfile_declare: libsndfile not found under ${PKG_PREFIX}\n"
            "  include: ${_SNDFILE_INCLUDE_DIR}\n"
            "  library: ${_SNDFILE_LIBRARY}")
    endif()

    add_library(sndfile::sndfile UNKNOWN IMPORTED GLOBAL)
    set_target_properties(sndfile::sndfile PROPERTIES
        IMPORTED_LOCATION "${_SNDFILE_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_SNDFILE_INCLUDE_DIR}")

    register_package_dlls("${PKG_PREFIX}/bin/libsndfile*.dll")
endfunction()
