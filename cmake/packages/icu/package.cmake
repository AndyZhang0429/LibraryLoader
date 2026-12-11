# ICU: Unicode and globalization support (https://icu.unicode.org/)
# ICU4C builds with its own configure script plus makefiles
# (runConfigureICU + make + make install), so this recipe uses the "make"
# install method. On Windows that needs an MSYS2/MinGW shell environment:
# bash (to run runConfigureICU) and GNU make on PATH, or -DMAKE_PROGRAM=...
#
# Library names differ between the platforms:
#   MinGW/MSYS2 : libicuuc, libicuin,  libicudt
#   MSVC        : sicuuc,   sicuin,    sicudt
#   Unix        : libicuuc, libicui18n, libicudata

set(PKG_DOWNLOAD_TIMEOUT 1800)
set(PKG_BUILD_SYSTEM make)
set(PKG_SOURCE_SUBDIR "icu4c/source")
set(PKG_VERSION "79.1")
set(PKG_LOCATE_HEADER "include/unicode/uvernum.h")
set(PKG_LOCATE_GLOBS
    "lib*/libicuuc.*" "lib*/sicuuc.lib" "lib*/icuuc.lib")
set(PKG_URLS
    "https://github.com/unicode-org/icu/releases/download/release-79.1/icu4c-79.1-sources.tgz")

# runConfigureICU is a shell script; the platform name matches the ICU docs
# (MinGW for MinGW-w64 via MSYS2, Linux, macOS, Cygwin, ...). CC/CXX are passed
# explicitly: the configure process inherits PATH, which may not contain the
# compiler the project was configured with.
find_program(_ICU_BASH NAMES bash)
if(NOT _ICU_BASH)
    foreach(_candidate
            "D:/msys64/usr/bin/bash.exe"
            "C:/msys64/usr/bin/bash.exe"
            "C:/Program Files/Git/bin/bash.exe")
        if(EXISTS "${_candidate}")
            set(_ICU_BASH "${_candidate}")
            break()
        endif()
    endforeach()
endif()

if(_ICU_BASH)
    set(PKG_CONFIGURE_COMMAND
        "${CMAKE_COMMAND}" -E env
        "CC=${CMAKE_C_COMPILER}"
        "CXX=${CMAKE_CXX_COMPILER}"
        "${_ICU_BASH}" "runConfigureICU" "MinGW"
        "--prefix=${PKG_PREFIX}"
        "--enable-static" "--disable-shared"
        "--disable-tests" "--disable-samples" "--disable-extras")
endif()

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
