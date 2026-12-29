# Opus: interactive speech and audio codec (https://opus-codec.org/)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS opus::opus)
set(PKG_VERSION "1.5.2")
set(PKG_LOCATE_HEADER "include/opus.h")
set(PKG_LOCATE_GLOBS "lib*/libopus.*" "lib*/opus.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DOPUS_BUILD_PROGRAMS=OFF
    -DOPUS_BUILD_TESTING=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/xiph/opus/releases/download/v1.5.2/opus-1.5.2.tar.gz")

function(pkg_opus_declare)
    if(TARGET opus::opus)
        return()
    endif()

    find_path(_OPUS_INCLUDE_DIR opus.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_OPUS_LIBRARY NAMES opus
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _OPUS_INCLUDE_DIR OR NOT _OPUS_LIBRARY)
        message(FATAL_ERROR
            "pkg_opus_declare: Opus not found under ${PKG_PREFIX}\n"
            "  include: ${_OPUS_INCLUDE_DIR}\n"
            "  library: ${_OPUS_LIBRARY}")
    endif()

    add_library(opus::opus UNKNOWN IMPORTED GLOBAL)
    set_target_properties(opus::opus PROPERTIES
        IMPORTED_LOCATION "${_OPUS_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_OPUS_INCLUDE_DIR}")

    register_package_dlls("${PKG_PREFIX}/bin/opus*.dll")
endfunction()
