# Generate the VS Code IntelliSense configuration (internal; called by
# load_package()).
#
# Writes the include directories of loaded packages to
# .vscode/c_cpp_properties.json:
#   - ${workspaceFolder}/** and the 3rdparty cache
#   - include directories of imported targets (including local SDKs like Vulkan)
#   - directories moved out of targets by demote_runtime_includes()
#
# Configuration:
#   GENERATE_INTELLISENSE    OFF disables generation (default ON)
#   INTELLISENSE_CONFIG_FILE output path (default <project root>/.vscode/c_cpp_properties.json)

include_guard(GLOBAL)

if(NOT COMMAND _loader_json_escape)
    include("${CMAKE_CURRENT_LIST_DIR}/PackageConfig.cmake")
endif()

option(GENERATE_INTELLISENSE "Automatically generate VS Code IntelliSense configuration after loading packages" ON)

if(NOT DEFINED INTELLISENSE_CONFIG_FILE)
    set(INTELLISENSE_CONFIG_FILE "${CMAKE_SOURCE_DIR}/.vscode/c_cpp_properties.json" CACHE FILEPATH
        "Auto-generated VS Code IntelliSense configuration file")
endif()

function(_loader_generate_intellisense)
    set(_output "${INTELLISENSE_CONFIG_FILE}")
    if(NOT GENERATE_INTELLISENSE)
        return()
    endif()

    # ${workspaceFolder} must be written to the JSON verbatim, not expanded by CMake.
    set(_workspace [[${workspaceFolder}]])
    set(_includes "${_workspace}/**")
    list(APPEND _includes
        "${_workspace}/3rdparty/**/include"
        "${_workspace}/3rdparty/**/Include")

    # Loaded packages -> include directories of imported targets.
    get_property(_packages GLOBAL PROPERTY LOADER_LOADED_PACKAGES)
    foreach(_package IN LISTS _packages)
        get_property(_targets GLOBAL PROPERTY "LOADER_TARGETS_${_package}")
        foreach(_target IN LISTS _targets)
            if(NOT TARGET "${_target}")
                continue()
            endif()
            foreach(_prop INTERFACE_INCLUDE_DIRECTORIES INTERFACE_SYSTEM_INCLUDE_DIRECTORIES)
                get_target_property(_dirs "${_target}" ${_prop})
                if(NOT _dirs)
                    continue()
                endif()
                foreach(_dir IN LISTS _dirs)
                    # Skip generator expressions and non-existent directories.
                    if(_dir MATCHES "\\$<" OR NOT IS_DIRECTORY "${_dir}")
                        continue()
                    endif()
                    file(TO_CMAKE_PATH "${_dir}" _dir)
                    list(APPEND _includes "${_dir}")
                endforeach()
            endforeach()
        endforeach()
    endforeach()

    # Directories removed from targets by demote_runtime_includes() (still needed
    # by IntelliSense).
    get_property(_demoted GLOBAL PROPERTY LOADER_DEMOTED_INCLUDE_DIRS)
    foreach(_dir IN LISTS _demoted)
        if(_dir AND IS_DIRECTORY "${_dir}")
            file(TO_CMAKE_PATH "${_dir}" _dir)
            list(APPEND _includes "${_dir}")
        endif()
    endforeach()

    list(REMOVE_DUPLICATES _includes)

    # Compiler, standards and IntelliSense mode.
    set(_compiler "${CMAKE_CXX_COMPILER}")
    if(NOT _compiler)
        set(_compiler "${CMAKE_C_COMPILER}")
    endif()
    if(_compiler)
        file(TO_CMAKE_PATH "${_compiler}" _compiler)
    endif()

    if(CMAKE_CXX_STANDARD)
        set(_cpp_standard "c++${CMAKE_CXX_STANDARD}")
    else()
        set(_cpp_standard "c++17")
    endif()
    if(CMAKE_C_STANDARD)
        set(_c_standard "c${CMAKE_C_STANDARD}")
    else()
        set(_c_standard "c17")
    endif()

    if(WIN32)
        if(CMAKE_CXX_COMPILER_ID STREQUAL "MSVC")
            set(_mode "windows-msvc")
        elseif(CMAKE_CXX_COMPILER_ID MATCHES "Clang")
            set(_mode "windows-clang")
        else()
            set(_mode "windows-gcc")
        endif()
    elseif(APPLE)
        set(_mode "macos-clang")
    elseif(CMAKE_CXX_COMPILER_ID MATCHES "Clang")
        set(_mode "linux-clang")
    else()
        set(_mode "linux-gcc")
    endif()
    if(CMAKE_SIZEOF_VOID_P EQUAL 4)
        string(APPEND _mode "-x86")
    else()
        string(APPEND _mode "-x64")
    endif()

    set(_json "{\n  \"configurations\": [\n    {\n")
    string(APPEND _json "      \"name\": \"LibraryLoader\",\n")
    string(APPEND _json "      \"includePath\": [\n")
    set(_first TRUE)
    foreach(_inc IN LISTS _includes)
        _loader_json_escape("${_inc}" _escaped)
        if(_first)
            set(_first FALSE)
        else()
            string(APPEND _json ",\n")
        endif()
        string(APPEND _json "        \"${_escaped}\"")
    endforeach()
    string(APPEND _json "\n      ],\n")
    string(APPEND _json "      \"defines\": [],\n")
    _loader_json_escape("${_compiler}" _compiler_escaped)
    string(APPEND _json "      \"compilerPath\": \"${_compiler_escaped}\",\n")
    string(APPEND _json "      \"cStandard\": \"${_c_standard}\",\n")
    string(APPEND _json "      \"cppStandard\": \"${_cpp_standard}\",\n")
    string(APPEND _json "      \"intelliSenseMode\": \"${_mode}\"\n")
    string(APPEND _json "    }\n  ],\n  \"version\": 4\n}\n")

    # Existing file: only overwrite a configuration generated by this function.
    if(EXISTS "${_output}")
        file(READ "${_output}" _existing)
        if(NOT _existing MATCHES "\"name\"[ \t]*:[ \t]*\"LibraryLoader\"")
            message(STATUS
                "IntelliSense: ${_output} already exists and was not generated automatically; skipping\n"
                "  delete it or set -DINTELLISENSE_CONFIG_FILE=<file> to use another location")
            return()
        endif()
        if(_existing STREQUAL _json)
            return()
        endif()
    endif()

    get_filename_component(_dir "${_output}" DIRECTORY)
    file(MAKE_DIRECTORY "${_dir}")
    file(WRITE "${_output}" "${_json}")
    message(STATUS "IntelliSense: updated ${_output}")
endfunction()
