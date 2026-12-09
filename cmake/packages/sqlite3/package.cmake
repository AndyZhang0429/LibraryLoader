# SQLite: embeddable SQL database engine (https://sqlite.org/)
# Upstream ships the amalgamation without any build system, so this package is
# local only: it uses an existing install (MSYS2, vcpkg, a hand build) and asks
# for the prefix with the picker when nothing is found.

set(PKG_AUTO_DOWNLOAD OFF)
set(PKG_VERSION "")
set(PKG_LOCATE_HEADER "include/sqlite3.h")
set(PKG_LOCATE_GLOBS "lib*/libsqlite3.*" "lib*/sqlite3.lib")

function(pkg_sqlite3_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/sqlite3.h"
        "SQLITE_VERSION[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_sqlite3_declare)
    if(TARGET sqlite3::sqlite3)
        return()
    endif()

    find_path(_SQLITE_INCLUDE_DIR sqlite3.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_SQLITE_LIBRARY NAMES sqlite3 sqlite3-static
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _SQLITE_INCLUDE_DIR OR NOT _SQLITE_LIBRARY)
        message(FATAL_ERROR
            "pkg_sqlite3_declare: SQLite not found under ${PKG_PREFIX}\n"
            "  include: ${_SQLITE_INCLUDE_DIR}\n"
            "  library: ${_SQLITE_LIBRARY}")
    endif()

    add_library(sqlite3::sqlite3 UNKNOWN IMPORTED GLOBAL)
    set_target_properties(sqlite3::sqlite3 PROPERTIES
        IMPORTED_LOCATION "${_SQLITE_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_SQLITE_INCLUDE_DIR}")

    _loader_version_from_file("${_SQLITE_INCLUDE_DIR}/sqlite3.h"
        "SQLITE_VERSION[ \t]+\"([0-9.]+)\"" _version)
    if(NOT "${_version}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_version}" PARENT_SCOPE)
    endif()

    register_package_dlls("${PKG_PREFIX}/bin/sqlite3*.dll")
endfunction()
