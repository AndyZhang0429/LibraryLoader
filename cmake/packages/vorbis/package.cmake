# Vorbis: Ogg Vorbis audio codec (https://xiph.org/vorbis/)
# Autotools build on top of Ogg.

set(PKG_DEPENDS ogg)
set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM make)
set(PKG_VERSION "1.3.7")
set(PKG_LOCATE_HEADER "include/vorbis/vorbisfile.h")
set(PKG_LOCATE_GLOBS "lib*/libvorbis.*" "lib*/vorbis.lib")
set(PKG_URLS
    "https://github.com/xiph/vorbis/releases/download/v1.3.7/libvorbis-1.3.7.tar.gz"
    "https://downloads.xiph.org/releases/vorbis/libvorbis-1.3.7.tar.gz")

find_program(_VORBIS_BASH NAMES bash)
if(NOT _VORBIS_BASH)
    foreach(_candidate
            "D:/msys64/usr/bin/bash.exe"
            "C:/msys64/usr/bin/bash.exe"
            "C:/Program Files/Git/bin/bash.exe")
        if(EXISTS "${_candidate}")
            set(_VORBIS_BASH "${_candidate}")
            break()
        endif()
    endforeach()
endif()

if(_VORBIS_BASH)
    set(_vorbis_configure
        "${CMAKE_COMMAND}" -E env
        "CC=${CMAKE_C_COMPILER}"
        "CXX=${CMAKE_CXX_COMPILER}"
        "${_VORBIS_BASH}" "configure"
        "--prefix=${PKG_PREFIX}"
        "--enable-static" "--disable-shared")

    get_property(_vorbis_ogg GLOBAL PROPERTY LOADER_PACKAGE_PREFIX_ogg)
    if(_vorbis_ogg)
        list(APPEND _vorbis_configure "--with-ogg=${_vorbis_ogg}")
    endif()

    if(WIN32 AND CMAKE_C_COMPILER)
        execute_process(
            COMMAND "${CMAKE_C_COMPILER}" -dumpmachine
            OUTPUT_VARIABLE _vorbis_triplet
            OUTPUT_STRIP_TRAILING_WHITESPACE
            ERROR_QUIET)
        if(_vorbis_triplet)
            list(APPEND _vorbis_configure
                "--build=${_vorbis_triplet}" "--host=${_vorbis_triplet}")
        endif()
    endif()

    set(PKG_CONFIGURE_COMMAND ${_vorbis_configure})
endif()

function(pkg_vorbis_declare)
    if(TARGET vorbis::vorbis)
        return()
    endif()

    find_path(_VORBIS_INCLUDE_DIR vorbis/vorbisfile.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    set(_libraries "")
    foreach(_name IN ITEMS vorbis vorbisfile)
        find_library(_VORBIS_${_name} NAMES "${_name}"
            HINTS "${PKG_PREFIX}"
            PATH_SUFFIXES lib lib64)
        if(_VORBIS_${_name})
            list(APPEND _libraries "${_VORBIS_${_name}}")
        endif()
    endforeach()

    if(NOT _VORBIS_INCLUDE_DIR OR NOT _libraries)
        message(FATAL_ERROR
            "pkg_vorbis_declare: Vorbis not found under ${PKG_PREFIX}\n"
            "  include: ${_VORBIS_INCLUDE_DIR}")
    endif()

    add_library(vorbis::vorbis UNKNOWN IMPORTED GLOBAL)
    set_target_properties(vorbis::vorbis PROPERTIES
        IMPORTED_LOCATION "${_VORBIS_vorbis}"
        INTERFACE_INCLUDE_DIRECTORIES "${_VORBIS_INCLUDE_DIR}")

    add_library(vorbis::vorbisfile UNKNOWN IMPORTED GLOBAL)
    set_target_properties(vorbis::vorbisfile PROPERTIES
        IMPORTED_LOCATION "${_VORBIS_vorbisfile}"
        INTERFACE_INCLUDE_DIRECTORIES "${_VORBIS_INCLUDE_DIR}")
    if(TARGET ogg::ogg)
        set_property(TARGET vorbis::vorbis APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES ogg::ogg)
        set_property(TARGET vorbis::vorbisfile APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES "vorbis::vorbis;ogg::ogg")
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/vorbis*.dll")
endfunction()
