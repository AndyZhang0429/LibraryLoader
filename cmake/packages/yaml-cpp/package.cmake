# yaml-cpp: YAML parser and emitter (https://github.com/jbeder/yaml-cpp)

set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS yaml-cpp::yaml-cpp)
set(PKG_VERSION "0.8.0")
set(PKG_LOCATE_HEADER "include/yaml-cpp/yaml.h")
set(PKG_LOCATE_GLOBS "lib*/libyaml-cpp.*" "lib*/yaml-cpp.lib")
set(PKG_CMAKE_ARGS
    -DYAML_CPP_BUILD_TESTS=OFF
    -DYAML_CPP_BUILD_TOOLS=OFF
    -DYAML_CPP_BUILD_CONTRIB=OFF
    -DYAML_BUILD_SHARED_LIBS=OFF
    -DBUILD_SHARED_LIBS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/jbeder/yaml-cpp/archive/refs/tags/0.8.0.tar.gz")

function(pkg_yaml_cpp_declare)
    if(TARGET yaml-cpp::yaml-cpp)
        return()
    endif()

    find_path(_YAML_INCLUDE_DIR yaml-cpp/yaml.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_YAML_LIBRARY NAMES yaml-cpp
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _YAML_INCLUDE_DIR OR NOT _YAML_LIBRARY)
        message(FATAL_ERROR
            "pkg_yaml_cpp_declare: yaml-cpp not found under ${PKG_PREFIX}\n"
            "  include: ${_YAML_INCLUDE_DIR}\n"
            "  library: ${_YAML_LIBRARY}")
    endif()

    add_library(yaml-cpp::yaml-cpp UNKNOWN IMPORTED GLOBAL)
    set_target_properties(yaml-cpp::yaml-cpp PROPERTIES
        IMPORTED_LOCATION "${_YAML_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_YAML_INCLUDE_DIR}")

    # yaml-cpp has no version macro in its headers; the recipe version is used
    # for cached/downloaded installs (local installs need NONE bounds).
    register_package_dlls("${PKG_PREFIX}/bin/yaml-cpp*.dll")
endfunction()
