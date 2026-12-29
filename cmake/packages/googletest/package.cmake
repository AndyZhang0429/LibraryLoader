# GoogleTest: C++ testing framework (https://github.com/google/googletest)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS "gtest::gtest;gtest::gtest_main;gmock::gmock;gmock::gmock_main")
set(PKG_VERSION "1.15.2")
set(PKG_LOCATE_HEADER "include/gtest/gtest.h")
set(PKG_LOCATE_GLOBS "lib*/libgtest.*" "lib*/gtest.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DBUILD_GMOCK=ON
    -DINSTALL_GTEST=ON)
set(PKG_SOURCE_URLS
    "https://github.com/google/googletest/archive/refs/tags/v1.15.2.tar.gz")

function(pkg_googletest_declare)
    if(TARGET gtest::gtest)
        return()
    endif()

    find_path(_GTEST_INCLUDE_DIR gtest/gtest.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    set(_targets "")
    foreach(_pair IN ITEMS "gtest:gtest" "gtest_main:gtest_main" "gmock:gmock" "gmock_main:gmock_main")
        string(REPLACE ":" ";" _parts "${_pair}")
        list(GET _parts 0 _key)
        list(GET _parts 1 _lib)
        find_library(_GTEST_${_lib} NAMES "${_lib}"
            HINTS "${PKG_PREFIX}"
            PATH_SUFFIXES lib lib64)
        if(_GTEST_${_lib} AND _GTEST_INCLUDE_DIR)
            add_library("gtest::${_key}" UNKNOWN IMPORTED GLOBAL)
            set_target_properties("gtest::${_key}" PROPERTIES
                IMPORTED_LOCATION "${_GTEST_${_lib}}"
                INTERFACE_INCLUDE_DIRECTORIES "${_GTEST_INCLUDE_DIR}")
            list(APPEND _targets "gtest::${_key}")
        endif()
    endforeach()

    if(NOT _GTEST_INCLUDE_DIR OR NOT _targets)
        message(FATAL_ERROR
            "pkg_googletest_declare: GoogleTest not found under ${PKG_PREFIX}\n"
            "  include: ${_GTEST_INCLUDE_DIR}")
    endif()

    set(PKG_TARGETS "${_targets}" PARENT_SCOPE)

    register_package_dlls("${PKG_PREFIX}/bin/gtest*.dll")
endfunction()
