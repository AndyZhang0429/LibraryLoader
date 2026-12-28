# FFmpeg: libavformat, libavcodec, libavutil and libswscale
# (https://ffmpeg.org/)
#
# Only the four libraries above are imported. The video tool only needs
# decoding/demuxing plus swscale, so audio decoding, libavfilter and
# libswresample are deliberately not exposed as targets.
#
# Windows: uses the LGPL shared build from FFmpeg-Builds (headers, import
# libraries and DLLs). Other platforms build from the official source tarball
# with only the requested decoders/demuxers enabled.

set(PKG_DOWNLOAD_TIMEOUT 1800)
set(PKG_VERSION "9.1")
set(PKG_TARGETS
    "ffmpeg::avformat;ffmpeg::avcodec;ffmpeg::avutil;ffmpeg::swscale")
set(PKG_LOCATE_HEADER "include/libavcodec/avcodec.h")
set(PKG_LOCATE_GLOBS
    "lib*/libavcodec.*" "lib*/avcodec.lib"
    "lib*/libavformat.*" "lib*/avformat.lib")

if(WIN32)
    if(CMAKE_SYSTEM_PROCESSOR MATCHES "^(ARM64|aarch64|arm64)$")
        set(_ffmpeg_win_arch winarm64)
    else()
        set(_ffmpeg_win_arch win64)
    endif()

    # FFmpeg-Builds publishes a stable "latest" URL for each release branch.
    # The archive contains both the MinGW import libraries (lib/*.dll.a) and
    # the MSVC import libraries (lib/*.lib).
    set(PKG_URLS
        "https://github.com/FFmpeg-Builds/FFmpeg-Builds/releases/download/latest/ffmpeg-n9.1-latest-${_ffmpeg_win_arch}-lgpl-shared-9.1.zip")
else()
    set(PKG_BUILD_SYSTEM make)
    set(PKG_URLS "https://ffmpeg.org/releases/ffmpeg-9.1.tar.xz")

    # A native FFmpeg build is driven by its POSIX configure script. The
    # compiler is passed explicitly because PATH need not contain the compiler
    # selected for this CMake project.
    _loader_find_bash(_FFMPEG_BASH _FFMPEG_BASH_KIND)
    _loader_safe_compilers(_FFMPEG_CC _FFMPEG_CXX)
    if(_FFMPEG_BASH AND _FFMPEG_CC)
        set(_ffmpeg_configure
            "--prefix=${PKG_PREFIX}"
            "--enable-shared"
            "--disable-static"
            "--disable-programs"
            "--disable-doc"
            "--disable-autodetect"
            "--disable-network"
            "--disable-avdevice"
            "--disable-avfilter"
            "--disable-swresample"
            "--disable-postproc"
            "--disable-everything"
            "--enable-avformat"
            "--enable-avcodec"
            "--enable-avutil"
            "--enable-swscale"
            "--enable-protocol=file"
            "--enable-demuxer=mov,matroska,avi"
            "--enable-decoder=h264,hevc,vp8,vp9,av1"
            "--enable-parser=h264,hevc,vp8,vp9,av1"
            "--disable-x86asm")
        string(REPLACE ";" " " _ffmpeg_configure "${_ffmpeg_configure}")
        set(PKG_CONFIGURE_COMMAND
            "${CMAKE_COMMAND}" -E env
            "CC=${_FFMPEG_CC}"
            "CXX=${_FFMPEG_CXX}"
            "${_FFMPEG_BASH}" -c
            "exec ./configure ${_ffmpeg_configure}")
    else()
        # No POSIX shell or compiler: downloading the source would fail.
        set(PKG_AUTO_DOWNLOAD OFF)
    endif()
endif()

function(pkg_ffmpeg_version root out)
    set(${out} "" PARENT_SCOPE)
    set(_header "${root}/include/libavutil/ffversion.h")
    if(NOT EXISTS "${_header}")
        return()
    endif()
    _loader_version_from_file("${_header}"
        "FFMPEG_VERSION[ \t]+\"([^\"]+)\"" _raw)
    if("${_raw}" STREQUAL "")
        return()
    endif()
    # Release branches report "9.1", while snapshot builds report
    # "N-12345-gabcdef". Only a release-like value is usable for version ranges.
    if(_raw MATCHES "^[nN]?([0-9]+(\\.[0-9]+)*)")
        set(${out} "${CMAKE_MATCH_1}" PARENT_SCOPE)
    endif()
endfunction()

# Find one of the four FFmpeg libraries. On MSVC, find_library() only knows
# ".lib"; FFmpeg-Builds also ships ".lib" files, so the fallback keeps the
# MinGW-style import library working when a build only provides "lib*.dll.a".
function(_ffmpeg_find_library component out)
    string(TOUPPER "${component}" _upper)
    find_library(_FFMPEG_${_upper}_LIBRARY NAMES "${component}"
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64
        NO_DEFAULT_PATH)
    if(_FFMPEG_${_upper}_LIBRARY)
        set(${out} "${_FFMPEG_${_upper}_LIBRARY}" PARENT_SCOPE)
        return()
    endif()

    find_file(_FFMPEG_${_upper}_FILE
        NAMES "lib${component}.dll.a" "lib${component}.a" "${component}.lib"
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64
        NO_DEFAULT_PATH)
    set(${out} "${_FFMPEG_${_upper}_FILE}" PARENT_SCOPE)
endfunction()

function(pkg_ffmpeg_declare)
    if(TARGET ffmpeg::avcodec)
        return()
    endif()

    find_path(_FFMPEG_INCLUDE_DIR libavcodec/avcodec.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include
        NO_DEFAULT_PATH)
    if(NOT _FFMPEG_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_ffmpeg_declare: FFmpeg headers not found under ${PKG_PREFIX}\n"
            "  expected: include/libavcodec/avcodec.h")
    endif()

    set(_ffmpeg_missing "")
    foreach(_component IN ITEMS avformat avcodec avutil swscale)
        _ffmpeg_find_library("${_component}" _library)
        if(NOT _library)
            list(APPEND _ffmpeg_missing "${_component}")
            continue()
        endif()

        add_library("ffmpeg::${_component}" UNKNOWN IMPORTED GLOBAL)
        set_target_properties("ffmpeg::${_component}" PROPERTIES
            IMPORTED_LOCATION "${_library}"
            INTERFACE_INCLUDE_DIRECTORIES "${_FFMPEG_INCLUDE_DIR}")
    endforeach()

    if(_ffmpeg_missing)
        message(FATAL_ERROR
            "pkg_ffmpeg_declare: FFmpeg libraries not found under ${PKG_PREFIX}: "
            "${_ffmpeg_missing}\n"
            "  expected: libavformat, libavcodec, libavutil and libswscale")
    endif()

    # Static builds need the component order; shared builds do not, so adding
    # it to the link interface keeps both working.
    set_property(TARGET ffmpeg::avcodec APPEND PROPERTY
        INTERFACE_LINK_LIBRARIES ffmpeg::avutil)
    set_property(TARGET ffmpeg::avformat APPEND PROPERTY
        INTERFACE_LINK_LIBRARIES "ffmpeg::avcodec;ffmpeg::avutil")
    set_property(TARGET ffmpeg::swscale APPEND PROPERTY
        INTERFACE_LINK_LIBRARIES ffmpeg::avutil)

    _loader_version_from_file("${_FFMPEG_INCLUDE_DIR}/libavutil/ffversion.h"
        "FFMPEG_VERSION[ \t]+\"([^\"]+)\"" _ffmpeg_raw)
    if(_ffmpeg_raw MATCHES "^[nN]?([0-9]+(\\.[0-9]+)*)")
        set(PKG_RESOLVED_VERSION "${CMAKE_MATCH_1}" PARENT_SCOPE)
    endif()

    # Runtime DLLs are versioned (avcodec-63.dll, avformat-63.dll, ...);
    # unversioned names are included for other packagers.
    register_package_dlls(
        "${PKG_PREFIX}/bin/avformat-*.dll" "${PKG_PREFIX}/bin/avformat.dll"
        "${PKG_PREFIX}/bin/avcodec-*.dll"  "${PKG_PREFIX}/bin/avcodec.dll"
        "${PKG_PREFIX}/bin/avutil-*.dll"   "${PKG_PREFIX}/bin/avutil.dll"
        "${PKG_PREFIX}/bin/swscale-*.dll"  "${PKG_PREFIX}/bin/swscale.dll")
endfunction()
