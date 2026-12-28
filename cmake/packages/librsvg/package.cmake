# librsvg: SVG rendering library (https://gnome.pages.gitlab.gnome.org/librsvg/)
#
# librsvg is installed by MSYS2, vcpkg, Homebrew or the distribution's package
# manager; this recipe is local-only. The imported target carries the include
# and link information of the public dependencies (glib/gobject, cairo,
# gdk-pixbuf, pango, fontconfig, harfbuzz, freetype), so callers only need:
#
#   load_package(librsvg 2.50 NONE)
#   link_packages(app PRIVATE librsvg)
#
# Runtime DLLs for the whole stack are registered with the package, and on
# Windows fontconfig's configuration tree is deployed to etc/fonts next to the
# executable (where fontconfig looks when its DLL is copied next to the exe).

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_VERSION "2.63.5")
set(PKG_TARGETS "librsvg::librsvg")
set(PKG_LOCATE_HEADER
    "include/librsvg-2.0/librsvg/rsvg.h;include/librsvg/rsvg.h")
set(PKG_LOCATE_GLOBS
    "lib*/librsvg-2.*" "lib*/librsvg-2.dll.a" "lib*/librsvg-2.lib"
    "lib*/librsvg-2-2.*" "lib*/rsvg-2.*")

function(pkg_librsvg_version root out)
    set(${out} "" PARENT_SCOPE)
    foreach(_header
            "${root}/include/librsvg-2.0/librsvg/rsvg-version.h"
            "${root}/include/librsvg/rsvg-version.h")
        if(NOT EXISTS "${_header}")
            continue()
        endif()
        _loader_version_from_file("${_header}"
            "LIBRSVG_VERSION[ \t]+\"([0-9.]+)\"" _version)
        if(NOT "${_version}" STREQUAL "")
            set(${out} "${_version}" PARENT_SCOPE)
            return()
        endif()
        _loader_version_from_file("${_header}"
            "LIBRSVG_MAJOR_VERSION[ \t(]+([0-9]+)" _major)
        _loader_version_from_file("${_header}"
            "LIBRSVG_MINOR_VERSION[ \t(]+([0-9]+)" _minor)
        _loader_version_from_file("${_header}"
            "LIBRSVG_MICRO_VERSION[ \t(]+([0-9]+)" _micro)
        if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL ""
           AND NOT "${_micro}" STREQUAL "")
            set(${out} "${_major}.${_minor}.${_micro}" PARENT_SCOPE)
            return()
        endif()
    endforeach()
endfunction()

# Both find_library() and find_file() store their result in a cache variable.
# The caller passes a unique variable name per imported target.
function(_librsvg_find_library out)
    set(_names ${ARGN})
    find_library(${out} NAMES ${_names}
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64
        NO_DEFAULT_PATH)
    if(NOT ${out})
        # find_library() only searches the suffixes of the active toolchain. On
        # MSVC that excludes the MinGW-style import libraries next to a .dll,
        # so also look for the explicit file names.
        set(_fallbacks "")
        foreach(_name IN LISTS _names)
            list(APPEND _fallbacks
                "lib${_name}.dll.a" "lib${_name}.a" "${_name}.lib")
        endforeach()
        find_file(${out} NAMES ${_fallbacks}
            HINTS "${PKG_PREFIX}"
            PATH_SUFFIXES lib lib64
            NO_DEFAULT_PATH)
    endif()
    set(${out} "${${out}}" PARENT_SCOPE)
endfunction()

function(_librsvg_find_include out header)
    find_path(${out} "${header}"
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES ${ARGN}
        NO_DEFAULT_PATH)
    set(${out} "${${out}}" PARENT_SCOPE)
endfunction()

function(_librsvg_import target)
    if(TARGET "${target}")
        return()
    endif()
    string(MAKE_C_IDENTIFIER "${target}" _ident)
    set(_var "_LIBRSVG_LIB_${_ident}")
    _librsvg_find_library(${_var} ${ARGN})
    if(NOT ${_var})
        message(FATAL_ERROR
            "pkg_librsvg_declare: library for ${target} not found under ${PKG_PREFIX}\n"
            "  names tried: ${ARGN}")
    endif()
    add_library("${target}" UNKNOWN IMPORTED GLOBAL)
    set_target_properties("${target}" PROPERTIES
        IMPORTED_LOCATION "${${_var}}")
    message(STATUS "pkg_librsvg_declare: ${target} -> ${${_var}}")
endfunction()

function(pkg_librsvg_declare)
    if(TARGET librsvg::librsvg)
        return()
    endif()

    _librsvg_find_include(_LIBRSVG_INCLUDE_DIR librsvg/rsvg.h
        include/librsvg-2.0 include/librsvg include)
    if(NOT _LIBRSVG_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_librsvg_declare: librsvg headers not found under ${PKG_PREFIX}\n"
            "  expected: include/librsvg-2.0/librsvg/rsvg.h")
    endif()

    # Public headers of rsvg.h.
    _librsvg_find_include(_LIBRSVG_GLIB_INCLUDE glib.h
        include/glib-2.0)
    _librsvg_find_include(_LIBRSVG_GLIB_CONFIG_INCLUDE glibconfig.h
        lib/glib-2.0/include lib64/glib-2.0/include include/glib-2.0)
    _librsvg_find_include(_LIBRSVG_CAIRO_INCLUDE cairo.h include/cairo)
    _librsvg_find_include(_LIBRSVG_GDK_PIXBUF_INCLUDE gdk-pixbuf/gdk-pixbuf.h
        include/gdk-pixbuf-2.0)

    # Indirect runtime dependencies of the SVG stack.
    _librsvg_find_include(_LIBRSVG_PANGO_INCLUDE pango/pango.h include/pango-1.0)
    _librsvg_find_include(_LIBRSVG_FONTCONFIG_INCLUDE fontconfig/fontconfig.h
        include)
    _librsvg_find_include(_LIBRSVG_HARFBUZZ_INCLUDE hb.h
        include/harfbuzz include)
    _librsvg_find_include(_LIBRSVG_FREETYPE_INCLUDE freetype/freetype.h
        include/freetype2 include)

    set(_librsvg_missing_includes "")
    foreach(_var IN ITEMS
            _LIBRSVG_GLIB_INCLUDE
            _LIBRSVG_GLIB_CONFIG_INCLUDE
            _LIBRSVG_CAIRO_INCLUDE
            _LIBRSVG_GDK_PIXBUF_INCLUDE
            _LIBRSVG_PANGO_INCLUDE
            _LIBRSVG_FONTCONFIG_INCLUDE
            _LIBRSVG_HARFBUZZ_INCLUDE
            _LIBRSVG_FREETYPE_INCLUDE)
        if(NOT ${_var})
            list(APPEND _librsvg_missing_includes "${_var}")
        endif()
    endforeach()
    if(_librsvg_missing_includes)
        message(FATAL_ERROR
            "pkg_librsvg_declare: librsvg dependencies are incomplete under ${PKG_PREFIX}\n"
            "  missing include directories: ${_librsvg_missing_includes}\n"
            "  install librsvg together with its dependencies (glib, cairo,\n"
            "  gdk-pixbuf, pango, fontconfig, harfbuzz and freetype).")
    endif()

    # The library names follow pkg-config, not the header directory names
    # (gdk-pixbuf's library is libgdk_pixbuf-2.0).
    _librsvg_import(librsvg::glib glib-2.0)
    _librsvg_import(librsvg::gobject gobject-2.0)
    _librsvg_import(librsvg::gio gio-2.0)
    _librsvg_import(librsvg::gmodule gmodule-2.0)
    _librsvg_import(librsvg::cairo cairo cairo-2)
    _librsvg_import(librsvg::cairo-gobject cairo-gobject cairo-gobject-2)
    _librsvg_import(librsvg::gdk-pixbuf gdk_pixbuf-2.0 gdk-pixbuf-2.0)
    _librsvg_import(librsvg::pango pango-1.0)
    _librsvg_import(librsvg::pangocairo pangocairo-1.0)
    _librsvg_import(librsvg::fontconfig fontconfig)
    _librsvg_import(librsvg::harfbuzz harfbuzz)
    _librsvg_import(librsvg::freetype freetype freetype2)
    _librsvg_import(librsvg::librsvg rsvg-2 rsvg-2.0 librsvg-2)

    set(_glib_includes
        "${_LIBRSVG_GLIB_INCLUDE};${_LIBRSVG_GLIB_CONFIG_INCLUDE}")
    foreach(_target IN ITEMS
            librsvg::glib librsvg::gobject librsvg::gio librsvg::gmodule)
        set_target_properties("${_target}" PROPERTIES
            INTERFACE_INCLUDE_DIRECTORIES "${_glib_includes}")
    endforeach()
    foreach(_target IN ITEMS librsvg::cairo librsvg::cairo-gobject)
        set_target_properties("${_target}" PROPERTIES
            INTERFACE_INCLUDE_DIRECTORIES
            "${_LIBRSVG_CAIRO_INCLUDE};${PKG_PREFIX}/include")
    endforeach()
    set_target_properties(librsvg::gdk-pixbuf PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_LIBRSVG_GDK_PIXBUF_INCLUDE}")
    foreach(_target IN ITEMS librsvg::pango librsvg::pangocairo)
        set_target_properties("${_target}" PROPERTIES
            INTERFACE_INCLUDE_DIRECTORIES "${_LIBRSVG_PANGO_INCLUDE}")
    endforeach()
    set_target_properties(librsvg::fontconfig PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_LIBRSVG_FONTCONFIG_INCLUDE}")
    set_target_properties(librsvg::harfbuzz PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES
        "${_LIBRSVG_HARFBUZZ_INCLUDE};${PKG_PREFIX}/include")
    set_target_properties(librsvg::freetype PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES
        "${_LIBRSVG_FREETYPE_INCLUDE};${PKG_PREFIX}/include")

    # libxml2 is an internal dependency of librsvg (not part of its public
    # headers). Add it when the install provides it so static builds link too.
    _librsvg_find_include(_LIBRSVG_LIBXML2_INCLUDE libxml/parser.h
        include/libxml2 include)
    _librsvg_find_library(_LIBRSVG_LIBXML2_LIBRARY xml2 libxml2)
    if(_LIBRSVG_LIBXML2_INCLUDE AND _LIBRSVG_LIBXML2_LIBRARY)
        add_library(librsvg::libxml2 UNKNOWN IMPORTED GLOBAL)
        set_target_properties(librsvg::libxml2 PROPERTIES
            IMPORTED_LOCATION "${_LIBRSVG_LIBXML2_LIBRARY}"
            INTERFACE_INCLUDE_DIRECTORIES "${_LIBRSVG_LIBXML2_INCLUDE}")
    endif()

    # Link order matters for static archives; shared import libraries accept
    # the same order.
    set_property(TARGET librsvg::gobject APPEND PROPERTY
        INTERFACE_LINK_LIBRARIES librsvg::glib)
    set_property(TARGET librsvg::gmodule APPEND PROPERTY
        INTERFACE_LINK_LIBRARIES librsvg::glib)
    set_property(TARGET librsvg::gio APPEND PROPERTY
        INTERFACE_LINK_LIBRARIES "librsvg::gobject;librsvg::glib")
    set_property(TARGET librsvg::cairo-gobject APPEND PROPERTY
        INTERFACE_LINK_LIBRARIES "librsvg::cairo;librsvg::gobject;librsvg::glib")
    set_property(TARGET librsvg::gdk-pixbuf APPEND PROPERTY
        INTERFACE_LINK_LIBRARIES "librsvg::gobject;librsvg::glib")
    set_property(TARGET librsvg::pango APPEND PROPERTY
        INTERFACE_LINK_LIBRARIES
        "librsvg::gobject;librsvg::gio;librsvg::glib;librsvg::cairo;librsvg::fontconfig;librsvg::harfbuzz;librsvg::freetype")
    set_property(TARGET librsvg::pangocairo APPEND PROPERTY
        INTERFACE_LINK_LIBRARIES "librsvg::pango;librsvg::cairo;librsvg::gobject;librsvg::glib")
    set_property(TARGET librsvg::fontconfig APPEND PROPERTY
        INTERFACE_LINK_LIBRARIES librsvg::freetype)
    set_property(TARGET librsvg::harfbuzz APPEND PROPERTY
        INTERFACE_LINK_LIBRARIES "librsvg::freetype;librsvg::glib")

    set_target_properties(librsvg::librsvg PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_LIBRSVG_INCLUDE_DIR}")
    set(_librsvg_dependencies "")
    foreach(_target IN ITEMS
            librsvg::pangocairo
            librsvg::pango
            librsvg::gdk-pixbuf
            librsvg::cairo-gobject
            librsvg::cairo
            librsvg::gobject
            librsvg::gio
            librsvg::gmodule
            librsvg::glib
            librsvg::fontconfig
            librsvg::libxml2
            librsvg::harfbuzz
            librsvg::freetype)
        if(TARGET "${_target}")
            list(APPEND _librsvg_dependencies "${_target}")
        endif()
    endforeach()
    set_property(TARGET librsvg::librsvg APPEND PROPERTY
        INTERFACE_LINK_LIBRARIES "${_librsvg_dependencies}")

    _loader_version_from_file(
        "${_LIBRSVG_INCLUDE_DIR}/librsvg/rsvg-version.h"
        "LIBRSVG_VERSION[ \t]+\"([0-9.]+)\"" _librsvg_version)
    if(NOT _librsvg_version)
        _loader_version_from_file(
            "${_LIBRSVG_INCLUDE_DIR}/librsvg/rsvg-version.h"
            "LIBRSVG_MAJOR_VERSION[ \t(]+([0-9]+)" _librsvg_major)
        _loader_version_from_file(
            "${_LIBRSVG_INCLUDE_DIR}/librsvg/rsvg-version.h"
            "LIBRSVG_MINOR_VERSION[ \t(]+([0-9]+)" _librsvg_minor)
        _loader_version_from_file(
            "${_LIBRSVG_INCLUDE_DIR}/librsvg/rsvg-version.h"
            "LIBRSVG_MICRO_VERSION[ \t(]+([0-9]+)" _librsvg_micro)
        if(NOT "${_librsvg_major}" STREQUAL "" AND NOT "${_librsvg_minor}" STREQUAL ""
           AND NOT "${_librsvg_micro}" STREQUAL "")
            set(_librsvg_version
                "${_librsvg_major}.${_librsvg_minor}.${_librsvg_micro}")
        endif()
    endif()
    if(_librsvg_version)
        set(PKG_RESOLVED_VERSION "${_librsvg_version}" PARENT_SCOPE)
    endif()

    # Deploy every DLL of the stack, plus their common indirect runtime
    # dependencies found in the same prefix.
    register_package_dlls(
        "${PKG_PREFIX}/bin/librsvg-2*.dll"
        "${PKG_PREFIX}/bin/rsvg-2*.dll"
        "${PKG_PREFIX}/bin/libglib-2.0-*.dll" "${PKG_PREFIX}/bin/glib-2.0.dll"
        "${PKG_PREFIX}/bin/libgobject-2.0-*.dll" "${PKG_PREFIX}/bin/gobject-2.0.dll"
        "${PKG_PREFIX}/bin/libgio-2.0-*.dll" "${PKG_PREFIX}/bin/gio-2.0.dll"
        "${PKG_PREFIX}/bin/libgmodule-2.0-*.dll" "${PKG_PREFIX}/bin/gmodule-2.0.dll"
        "${PKG_PREFIX}/bin/libgthread-2.0-*.dll"
        "${PKG_PREFIX}/bin/libcairo-2.dll" "${PKG_PREFIX}/bin/libcairo-gobject-2.dll"
        "${PKG_PREFIX}/bin/libgdk_pixbuf-2.0-*.dll"
        "${PKG_PREFIX}/bin/libpango-1.0-*.dll" "${PKG_PREFIX}/bin/libpangocairo-1.0-*.dll"
        "${PKG_PREFIX}/bin/libpangoft2-1.0-*.dll" "${PKG_PREFIX}/bin/libpangowin32-1.0-*.dll"
        "${PKG_PREFIX}/bin/libfontconfig-*.dll"
        "${PKG_PREFIX}/bin/libharfbuzz-*.dll"
        "${PKG_PREFIX}/bin/libfreetype-*.dll"
        "${PKG_PREFIX}/bin/libxml2-*.dll"
        "${PKG_PREFIX}/bin/libpixman-1-*.dll"
        "${PKG_PREFIX}/bin/libpng16-*.dll"
        "${PKG_PREFIX}/bin/libzstd-*.dll" "${PKG_PREFIX}/bin/zlib1.dll"
        "${PKG_PREFIX}/bin/libbz2-*.dll"
        "${PKG_PREFIX}/bin/libbrotlidec-*.dll" "${PKG_PREFIX}/bin/libbrotlicommon-*.dll"
        "${PKG_PREFIX}/bin/libgraphite2-*.dll"
        "${PKG_PREFIX}/bin/libexpat-*.dll"
        "${PKG_PREFIX}/bin/libintl-*.dll" "${PKG_PREFIX}/bin/libiconv-*.dll"
        "${PKG_PREFIX}/bin/libffi-*.dll"
        "${PKG_PREFIX}/bin/libpcre2-8-*.dll"
        "${PKG_PREFIX}/bin/libthai-*.dll" "${PKG_PREFIX}/bin/libdatrie-*.dll"
        "${PKG_PREFIX}/bin/libfribidi-*.dll"
        "${PKG_PREFIX}/bin/liblzma-*.dll")

    # Shared MSYS2/vcpkg builds also import the MinGW C++ runtime.
    get_target_property(_librsvg_runtime_library librsvg::librsvg
        IMPORTED_LOCATION)
    if(WIN32 AND "${_librsvg_runtime_library}" MATCHES "\\.dll\\.a$")
        foreach(_runtime IN ITEMS
                libstdc++-6.dll libgcc_s_seh-1.dll libgcc_s_dw2-1.dll
                libwinpthread-1.dll)
            if(EXISTS "${PKG_PREFIX}/bin/${_runtime}")
                register_package_dlls("${PKG_PREFIX}/bin/${_runtime}")
            endif()
        endforeach()
    endif()

    # fontconfig's Windows DllMain looks for etc/fonts next to the DLL (or next
    # to a bin/lib parent). copy_package_dlls() places both DLLs and this tree
    # in the executable directory, so system fonts are found without needing
    # FONTCONFIG_PATH to point into an MSYS2 installation.
    if(WIN32)
        if(EXISTS "${PKG_PREFIX}/etc/fonts/fonts.conf")
            register_package_runtime_dir("${PKG_PREFIX}/etc/fonts" "etc/fonts")
        else()
            # Installations without a packaged fontconfig configuration get a
            # minimal one that lists the Windows system font directories.
            set(_fontconfig_dir "${CMAKE_BINARY_DIR}/_loader/runtime/fontconfig")
            file(MAKE_DIRECTORY "${_fontconfig_dir}")
            if(NOT EXISTS "${_fontconfig_dir}/fonts.conf")
                file(WRITE "${_fontconfig_dir}/fonts.conf"
"<?xml version=\"1.0\"?>
<!DOCTYPE fontconfig SYSTEM \"urn:fontconfig:fonts.dtd\">
<fontconfig>
  <dir>WINDOWSFONTDIR</dir>
  <dir>WINDOWSUSERFONTDIR</dir>
  <alias><family>sans-serif</family><prefer>
    <family>Arial</family><family>Segoe UI</family><family>DejaVu Sans</family>
  </prefer></alias>
  <alias><family>serif</family><prefer>
    <family>Times New Roman</family><family>Georgia</family><family>DejaVu Serif</family>
  </prefer></alias>
  <alias><family>monospace</family><prefer>
    <family>Consolas</family><family>Courier New</family><family>DejaVu Sans Mono</family>
  </prefer></alias>
  <cachedir>LOCAL_APPDATA_FONTCONFIG_CACHE</cachedir>
</fontconfig>
")
            endif()
            register_package_runtime_dir("${_fontconfig_dir}" "etc/fonts")
        endif()
    endif()
endfunction()
