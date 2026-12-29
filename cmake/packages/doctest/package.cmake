# doctest: fast, header-only testing framework (https://github.com/doctest/doctest)

set(PKG_METHOD headers)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_TARGETS doctest::doctest)
set(PKG_VERSION "2.4.11")
set(PKG_LOCATE_HEADER "include/doctest/doctest.h")
set(PKG_HEADERS "doctest=include/doctest")
set(PKG_SOURCE_URLS
    "https://github.com/doctest/doctest/archive/refs/tags/v2.4.11.tar.gz")

function(pkg_doctest_version root out)
    set(${out} "" PARENT_SCOPE)
    _loader_version_from_file("${root}/include/doctest/doctest.h"
        "DOCTEST_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${root}/include/doctest/doctest.h"
        "DOCTEST_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${root}/include/doctest/doctest.h"
        "DOCTEST_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(${out} "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_doctest_declare)
    if(TARGET doctest::doctest)
        return()
    endif()

    find_path(_DOCTEST_INCLUDE_DIR doctest/doctest.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _DOCTEST_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_doctest_declare: doctest/doctest.h not found under ${PKG_PREFIX}")
    endif()

    add_library(doctest::doctest INTERFACE IMPORTED GLOBAL)
    set_target_properties(doctest::doctest PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_DOCTEST_INCLUDE_DIR}")

    _loader_version_from_file("${_DOCTEST_INCLUDE_DIR}/doctest/doctest.h"
        "DOCTEST_VERSION_MAJOR[ \t]+([0-9]+)" _major)
    _loader_version_from_file("${_DOCTEST_INCLUDE_DIR}/doctest/doctest.h"
        "DOCTEST_VERSION_MINOR[ \t]+([0-9]+)" _minor)
    _loader_version_from_file("${_DOCTEST_INCLUDE_DIR}/doctest/doctest.h"
        "DOCTEST_VERSION_PATCH[ \t]+([0-9]+)" _patch)
    if(NOT "${_major}" STREQUAL "" AND NOT "${_minor}" STREQUAL "" AND
       NOT "${_patch}" STREQUAL "")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}.${_patch}" PARENT_SCOPE)
    endif()
endfunction()
