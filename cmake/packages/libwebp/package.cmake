# WebP: image codec (https://developers.google.com/speed/webp)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS webp::webp)
set(PKG_VERSION "1.5.0")
set(PKG_LOCATE_HEADER "include/webp/decode.h")
set(PKG_LOCATE_GLOBS "lib*/libwebp.*" "lib*/webp.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DWEBP_BUILD_ANIM_UTILS=OFF
    -DWEBP_BUILD_CWEBP=OFF
    -DWEBP_BUILD_DWEBP=OFF
    -DWEBP_BUILD_GIF2WEBP=OFF
    -DWEBP_BUILD_IMG2WEBP=OFF
    -DWEBP_BUILD_VWEBP=OFF
    -DWEBP_BUILD_WEBPINFO=OFF
    -DWEBP_BUILD_WEBPMUX=OFF
    -DWEBP_BUILD_EXTRAS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/webmproject/libwebp/archive/refs/tags/v1.5.0.tar.gz")

function(pkg_libwebp_declare)
    if(TARGET webp::webp)
        return()
    endif()

    find_path(_WEBP_INCLUDE_DIR webp/decode.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    set(_libraries "")
    foreach(_name IN ITEMS webp webpdecoder webpdemux webpmux)
        find_library(_WEBP_${_name} NAMES "${_name}"
            HINTS "${PKG_PREFIX}"
            PATH_SUFFIXES lib lib64)
        if(_WEBP_${_name})
            list(APPEND _libraries "${_WEBP_${_name}}")
        endif()
    endforeach()

    if(NOT _WEBP_INCLUDE_DIR OR NOT _libraries)
        message(FATAL_ERROR
            "pkg_libwebp_declare: WebP not found under ${PKG_PREFIX}\n"
            "  include: ${_WEBP_INCLUDE_DIR}")
    endif()

    add_library(webp::webp UNKNOWN IMPORTED GLOBAL)
    set_target_properties(webp::webp PROPERTIES
        IMPORTED_LOCATION "${_WEBP_webp}"
        INTERFACE_INCLUDE_DIRECTORIES "${_WEBP_INCLUDE_DIR}")
    list(REMOVE_ITEM _libraries "${_WEBP_webp}")
    if(_libraries)
        set_property(TARGET webp::webp APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES "${_libraries}")
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/webp*.dll")
endfunction()
