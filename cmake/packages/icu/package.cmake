# ICU: Unicode and globalization support (https://icu.unicode.org/)
# ICU4C builds with its own configure script plus makefiles
# (runConfigureICU + make + make install), so this recipe uses the "make"
# install method. On Windows that needs an MSYS2/MinGW shell environment:
# bash (to run runConfigureICU) and GNU make on PATH, or -DMAKE_PROGRAM=...
#
# The source tarball extracts to a directory named "icu"; the build tree is its
# "source" subdirectory (runConfigureICU, configure, Makefile.in).
#
# Library names differ between the platforms. ICU's static build would normally
# add an "s" prefix (libsicuuc.a); pkg_icu_prepare() disables it so the tools
# (which link -licuuc) and the loader's targets agree on the names:
#   MinGW/MSYS2 shared : libicuuc.dll.a      static : libicuuc.a
#   MSVC                : icuuc.lib (import) static : icuuc.lib (not built here)
#   Unix                : libicuuc.so        static : libicuuc.a

set(PKG_DOWNLOAD_TIMEOUT 1800)
set(PKG_BUILD_SYSTEM make)
set(PKG_SOURCE_SUBDIR "source")
set(PKG_VERSION "79.1")
set(PKG_LOCATE_HEADER "include/unicode/uvernum.h")
set(PKG_LOCATE_GLOBS
    "lib*/libicuuc.*" "lib*/libsicuuc.*" "lib*/sicuuc.lib" "lib*/icuuc.lib")
set(PKG_SOURCE_URLS
    "https://github.com/unicode-org/icu/releases/download/release-79.1/icu4c-79.1-sources.tgz")

# runConfigureICU is a shell script; the platform name matches the ICU docs
# (MinGW for MinGW-w64 via MSYS2, Linux, macOS, Cygwin, ...). CC/CXX are passed
# explicitly: the configure process inherits PATH, which may not contain the
# compiler the project was configured with.
#
# ICU's configure script and generated makefiles split paths at spaces (a
# long-standing ICU build limitation), so the shell, compiler and install
# prefix handed to them must be space-free. _loader_find_bash() searches for
# Git for Windows / MSYS2 / MSYS (never WSL: it cannot drive the MSYS makefiles)
# and maps a shell whose path contains spaces through its 8.3 short name or a
# subst virtual drive.
_loader_find_bash(_ICU_BASH _ICU_BASH_KIND)

if(_ICU_BASH)
    _loader_safe_compilers(_ICU_CC _ICU_CXX)
    _loader_space_free_path("${PKG_PREFIX}" _ICU_PREFIX _ICU_PREFIX_KIND)
    _loader_posix_path("${_ICU_PREFIX}" _ICU_PREFIX_POSIX)
    _loader_sanitized_path_env(_ICU_INHERITED_PATH)
    set(_ICU_POSIX_PATH "/usr/local/bin:/usr/bin:/bin")
    if(_ICU_CC)
        get_filename_component(_ICU_CC_DIR "${_ICU_CC}" DIRECTORY)
        _loader_posix_path("${_ICU_CC_DIR}" _ICU_CC_DIR_POSIX)
        set(_ICU_POSIX_PATH "${_ICU_CC_DIR_POSIX}:${_ICU_POSIX_PATH}")
    endif()
    if(_ICU_INHERITED_PATH)
        set(_ICU_POSIX_PATH "${_ICU_POSIX_PATH}:${_ICU_INHERITED_PATH}")
    endif()

    set(_ICU_CONFIGURE_OPTS
        "--prefix='${_ICU_PREFIX_POSIX}'"
        "--enable-static" "--disable-shared"
        "--disable-tests" "--disable-samples" "--disable-extras")

    # Force ICU to see MinGW as the host. Without --host it relies on
    # config.guess, which reports MSYS/unknown when MSYSTEM is not set in the
    # environment; make then fails with "configure could not detect your
    # platform".
    if(WIN32 AND _ICU_CC)
        execute_process(
            COMMAND "${_ICU_CC}" -dumpmachine
            OUTPUT_VARIABLE _ICU_TRIPLET
            OUTPUT_STRIP_TRAILING_WHITESPACE
            ERROR_QUIET)
        if(_ICU_TRIPLET)
            list(APPEND _ICU_CONFIGURE_OPTS
                "--build=${_ICU_TRIPLET}" "--host=${_ICU_TRIPLET}")
        endif()
    endif()
    string(REPLACE ";" " " _ICU_CONFIGURE_OPTS_STR "${_ICU_CONFIGURE_OPTS}")

    # Inside bash, invoke runConfigureICU with the shell's own bash (found on
    # PATH as /usr/bin/bash): passing the absolute shell path again would
    # reintroduce spaces when the shell lives in "Program Files".
    set(PKG_CONFIGURE_COMMAND
        "${CMAKE_COMMAND}" -E env
        "CC=${_ICU_CC}"
        "CXX=${_ICU_CXX}"
        "${_ICU_BASH}" -c
        "export PATH='${_ICU_POSIX_PATH}' && exec bash runConfigureICU MinGW ${_ICU_CONFIGURE_OPTS_STR}")
    set(PKG_MAKE_SHELL "${_ICU_BASH}")
endif()

# Source tweaks for the released tarball, applied right after extraction.
function(pkg_icu_prepare root)
    set(_source "${root}/source")

    # 1) ICU 79.1 uses C++14 digit separators (2022'02, 2021'10) inside #if
    #    expressions in common/unicode/utfiterator.h. GCC 16 rejects them
    #    ("missing binary operator before token"); replace with plain integers.
    set(_header "${_source}/common/unicode/utfiterator.h")
    if(EXISTS "${_header}")
        file(READ "${_header}" _text)
        if(_text MATCHES "[0-9]'[0-9]")
            string(REPLACE "2022'02" "202202" _text "${_text}")
            string(REPLACE "2021'10" "202110" _text "${_text}")
            file(WRITE "${_header}" "${_text}")
            message(STATUS "pkg_icu_prepare: replaced digit separators in ${_header}")
        endif()
    endif()

    # 2) MinGW static-only build: the mh-mingw64 fragment links the tools
    #    against the library names without the static "s" prefix (ICULIBS_UC
    #    etc.), while icudefs.mk.in builds libsicuuc.a/libsicuin.a/libsicudt.a.
    #    The tools then fail to link with undefined references. Build the static
    #    libraries under their normal names instead (like other packagers do).
    set(_defs "${_source}/icudefs.mk.in")
    if(EXISTS "${_defs}")
        file(READ "${_defs}" _text)
        string(REPLACE "STATIC_PREFIX_WHEN_USED = s" "STATIC_PREFIX_WHEN_USED =" _text "${_text}")
        string(REPLACE "STATIC_PREFIX = s" "STATIC_PREFIX =" _text "${_text}")
        file(WRITE "${_defs}" "${_text}")
        message(STATUS "pkg_icu_prepare: removed the static library prefix in ${_defs}")
    endif()

    # 3) MinGW install layout: the mh-mingw fragments set
    #    MINGW_MOVEDLLSTOBINDIR=YES, which moves the ICU data library into bin/
    #    and leaves only the stubdata libicudt.a in lib/. Consumers that link
    #    -licudt from lib/ then get an empty data library (U_FILE_ACCESS_ERROR,
    #    0 converters). We build static only (no DLLs), so install the data
    #    library into lib/ like the shared-install packages do.
    foreach(_frag IN ITEMS mh-mingw64 mh-mingw)
        set(_frag_file "${_source}/config/${_frag}")
        if(EXISTS "${_frag_file}")
            file(READ "${_frag_file}" _text)
            string(REPLACE "MINGW_MOVEDLLSTOBINDIR = YES" "MINGW_MOVEDLLSTOBINDIR = NO" _text "${_text}")
            file(WRITE "${_frag_file}" "${_text}")
        endif()
    endforeach()
    message(STATUS "pkg_icu_prepare: ICU data library installs into lib (MinGW static build)")
endfunction()

# Version of an install root; used before the package is declared so that an
# auto-discovered install outside the requested range can be rejected early.
function(pkg_icu_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/unicode/uvernum.h"
        "U_ICU_VERSION[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_icu_declare)
    if(TARGET icu::uc)
        # The targets already exist (created by an earlier load or by the
        # project): report the ones that are there so link_packages() works.
        set(_existing "")
        foreach(_component IN ITEMS uc i18n data)
            if(TARGET icu::${_component})
                list(APPEND _existing "icu::${_component}")
            endif()
        endforeach()
        set(PKG_TARGETS "${_existing}" PARENT_SCOPE)

        get_target_property(_existing_include icu::uc INTERFACE_INCLUDE_DIRECTORIES)
        if(_existing_include)
            _loader_version_from_file("${_existing_include}/unicode/uvernum.h"
                "U_ICU_VERSION[ \t]+\"([0-9.]+)\"" _existing_version)
            if(_existing_version)
                set(PKG_RESOLVED_VERSION "${_existing_version}" PARENT_SCOPE)
            endif()
        endif()
        return()
    endif()

    find_path(_ICU_INCLUDE_DIR unicode/uvernum.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    find_library(_ICU_UC_LIBRARY NAMES icuuc sicuuc
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)
    find_library(_ICU_I18N_LIBRARY NAMES icui18n icuin sicuin i18n
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)
    find_library(_ICU_DATA_LIBRARY NAMES icudata icudt sicudt
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _ICU_INCLUDE_DIR OR NOT _ICU_UC_LIBRARY)
        message(FATAL_ERROR
            "pkg_icu_declare: ICU not found under ${PKG_PREFIX}\n"
            "  include: ${_ICU_INCLUDE_DIR}\n"
            "  icuuc  : ${_ICU_UC_LIBRARY}")
    endif()

    set(_targets "")

    add_library(icu::uc UNKNOWN IMPORTED GLOBAL)
    set_target_properties(icu::uc PROPERTIES
        IMPORTED_LOCATION "${_ICU_UC_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_ICU_INCLUDE_DIR}")
    list(APPEND _targets icu::uc)

    if(_ICU_I18N_LIBRARY)
        add_library(icu::i18n UNKNOWN IMPORTED GLOBAL)
        set_target_properties(icu::i18n PROPERTIES
            IMPORTED_LOCATION "${_ICU_I18N_LIBRARY}"
            INTERFACE_INCLUDE_DIRECTORIES "${_ICU_INCLUDE_DIR}")
        set_property(TARGET icu::i18n APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES icu::uc)
        list(APPEND _targets icu::i18n)
    endif()

    if(_ICU_DATA_LIBRARY)
        add_library(icu::data UNKNOWN IMPORTED GLOBAL)
        set_target_properties(icu::data PROPERTIES
            IMPORTED_LOCATION "${_ICU_DATA_LIBRARY}"
            INTERFACE_INCLUDE_DIRECTORIES "${_ICU_INCLUDE_DIR}")
        set_property(TARGET icu::uc APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES icu::data)
        list(APPEND _targets icu::data)
    endif()

    # Only report the targets that actually exist: link_packages() would fail on
    # a name that was never created (for example a missing data library).
    set(PKG_TARGETS "${_targets}" PARENT_SCOPE)

    # Static ICU on Windows requires U_STATIC_IMPLEMENTATION in every consumer;
    # otherwise the ICU headers declare the API __declspec(dllimport). Shared ICU
    # resolves to an import library (libicuuc.dll.a on MinGW, icuuc.lib on MSVC).
    get_filename_component(_ICU_UC_NAME "${_ICU_UC_LIBRARY}" NAME)
    set(_ICU_SHARED FALSE)
    if(_ICU_UC_NAME MATCHES "\\.dll\\.a$" OR
       _ICU_UC_NAME MATCHES "^icu(uc|in|dt)\\.lib$")
        set(_ICU_SHARED TRUE)
    endif()
    if(WIN32 AND NOT _ICU_SHARED)
        foreach(_ICU_TARGET IN ITEMS icu::uc icu::i18n icu::data)
            if(TARGET "${_ICU_TARGET}")
                set_property(TARGET "${_ICU_TARGET}" APPEND PROPERTY
                    INTERFACE_COMPILE_DEFINITIONS U_STATIC_IMPLEMENTATION)
            endif()
        endforeach()
    endif()

    _loader_version_from_file("${_ICU_INCLUDE_DIR}/unicode/uvernum.h"
        "U_ICU_VERSION[ \t]+\"([0-9.]+)\"" _icu_version)
    if(_icu_version)
        set(PKG_RESOLVED_VERSION "${_icu_version}" PARENT_SCOPE)
    endif()

    # MSYS2 ships the shared libraries as libicuuc<major>.dll.
    register_package_dlls(
        "${PKG_PREFIX}/bin/libicu*.dll"
        "${PKG_PREFIX}/bin/icu*.dll")

    # A shared ICU is C++ and imports the MinGW runtime, which lives next to it in
    # an MSYS2 install; deploy it as well so the executable runs without MSYS2 on
    # PATH. A static ICU (our own build) matches no name here.
    if(WIN32 AND _ICU_UC_LIBRARY MATCHES "\\.dll\\.a$")
        foreach(_icu_runtime libstdc++-6.dll libgcc_s_seh-1.dll libwinpthread-1.dll)
            if(EXISTS "${PKG_PREFIX}/bin/${_icu_runtime}")
                register_package_dlls("${PKG_PREFIX}/bin/${_icu_runtime}")
            endif()
        endforeach()
    endif()

    message(STATUS "load_package(icu): ${_ICU_UC_LIBRARY}")
endfunction()
