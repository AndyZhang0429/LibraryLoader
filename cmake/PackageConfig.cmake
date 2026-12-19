# Package configuration, auto-discovery and path lookup.
#
# Public helpers:
#   ask_package_path(<name> <out_ok> <out_path>)
#       Resolves a package path: first the library-loader.json table, then
#       auto-discovery of local installs, then a picker dialog.
#       out_ok = 1 on success (out_path is the package root); 0 when the user
#       cancelled or nothing was found.
#   download_package(<name>) lives in LoadPackage.cmake and downloads/builds it.
#
# The main loading flow (LoadPackage.cmake) checks whether a package is already
# downloaded and, if not, calls ask_package_path(); when it returns 0 the flow
# either downloads automatically or fails.
#
# Normally included by LibraryLoader.cmake.

include_guard(GLOBAL)

# ------------------------------------------------------------
# JSON helpers
# ------------------------------------------------------------

# Read a JSON member: on success out=<value> and out_ok=TRUE; otherwise
# out="" and out_ok=FALSE.
function(_loader_json_try json out out_ok)
    string(JSON _val ERROR_VARIABLE _err GET "${json}" ${ARGN})
    if(_err STREQUAL "NOTFOUND")
        set(${out} "${_val}" PARENT_SCOPE)
        set(${out_ok} TRUE PARENT_SCOPE)
    else()
        set(${out} "" PARENT_SCOPE)
        set(${out_ok} FALSE PARENT_SCOPE)
    endif()
endfunction()

function(_loader_json_escape in out)
    string(REPLACE "\\" "\\\\" _s "${in}")
    string(REPLACE "\"" "\\\"" _s "${_s}")
    string(REPLACE "\n" "\\n" _s "${_s}")
    string(REPLACE "\r" "\\r" _s "${_s}")
    string(REPLACE "\t" "\\t" _s "${_s}")
    set(${out} "${_s}" PARENT_SCOPE)
endfunction()

function(_loader_split_spec spec out_key out_var out_type)
    string(REPLACE "|" ";" _parts "${spec}")
    list(GET _parts 0 _key)
    list(GET _parts 1 _var)
    list(GET _parts 2 _type)
    set(${out_key} "${_key}" PARENT_SCOPE)
    set(${out_var} "${_var}" PARENT_SCOPE)
    set(${out_type} "${_type}" PARENT_SCOPE)
endfunction()

# ------------------------------------------------------------
# Configuration file locations
# ------------------------------------------------------------

if(NOT DEFINED PACKAGE_CONFIG_FILE)
    set(PACKAGE_CONFIG_FILE "${CMAKE_SOURCE_DIR}/library-loader.json" CACHE FILEPATH
        "LibraryLoader JSON configuration file (settings and package paths)")
endif()

if(NOT DEFINED PACKAGE_PICKER)
    set(PACKAGE_PICKER "${CMAKE_CURRENT_LIST_DIR}/dialog/select_path.ps1" CACHE FILEPATH
        "Window script used to pick a package install directory")
endif()

# Settings: JSON key | CMake variable | type
set(_LOADER_SETTING_SPECS
    "toolchainId|TOOLCHAIN_ID|STRING"
    "packageCacheDir|PACKAGE_CACHE_DIR|PATH"
    "githubMirror|GITHUB_MIRROR|STRING"
    "downloadProgress|DOWNLOAD_PROGRESS|BOOL"
    "staticRuntime|STATIC_RUNTIME|BOOL"
    "promptWhenMissing|PACKAGE_PROMPT|BOOL")
set_property(GLOBAL PROPERTY LOADER_CFG_SETTING_SPECS "${_LOADER_SETTING_SPECS}")

# ------------------------------------------------------------
# In-memory configuration model
# ------------------------------------------------------------

# Stored key of a package: the existing entry when the name differs only in
# case, otherwise the name itself.
function(_loader_config_stored_key name out)
    get_property(_pkgs GLOBAL PROPERTY LOADER_CFG_PACKAGES)
    string(TOLOWER "${name}" _name_lower)
    set(_stored "${name}")
    foreach(_pkg IN LISTS _pkgs)
        string(TOLOWER "${_pkg}" _pkg_lower)
        if(_pkg_lower STREQUAL _name_lower)
            set(_stored "${_pkg}")
            break()
        endif()
    endforeach()
    set(${out} "${_stored}" PARENT_SCOPE)
endfunction()

function(_loader_config_set_package name method path by)
    _loader_config_stored_key("${name}" _stored)
    get_property(_pkgs GLOBAL PROPERTY LOADER_CFG_PACKAGES)
    if(NOT "${_stored}" IN_LIST _pkgs)
        set_property(GLOBAL APPEND PROPERTY LOADER_CFG_PACKAGES "${_stored}")
    endif()
    set_property(GLOBAL PROPERTY "LOADER_CFG_${_stored}_METHOD" "${method}")
    set_property(GLOBAL PROPERTY "LOADER_CFG_${_stored}_PATH" "${path}")
    set_property(GLOBAL PROPERTY "LOADER_CFG_${_stored}_BY" "${by}")
endfunction()

function(_loader_config_get_package name out_method out_path)
    _loader_config_stored_key("${name}" _stored)
    get_property(_method GLOBAL PROPERTY "LOADER_CFG_${_stored}_METHOD")
    get_property(_path GLOBAL PROPERTY "LOADER_CFG_${_stored}_PATH")
    set(${out_method} "${_method}" PARENT_SCOPE)
    set(${out_path} "${_path}" PARENT_SCOPE)
endfunction()

function(_loader_config_apply_setting key var type)
    get_property(_json GLOBAL PROPERTY LOADER_CFG_JSON)
    if(NOT _json)
        return()
    endif()

    _loader_json_try("${_json}" _val _ok "settings" "${key}")
    if(NOT _ok)
        return()
    endif()

    # Remember the value from the file so it is written back unchanged
    # (command-line -D overrides are not persisted).
    set_property(GLOBAL PROPERTY "LOADER_CFG_SET_${key}" "${_val}")
    set_property(GLOBAL PROPERTY "LOADER_CFG_SET_${key}_KNOWN" TRUE)

    if(DEFINED ${var})
        return()
    endif()

    if(type STREQUAL "BOOL")
        if(_val)
            set(${var} ON CACHE BOOL "from ${PACKAGE_CONFIG_FILE}")
        else()
            set(${var} OFF CACHE BOOL "from ${PACKAGE_CONFIG_FILE}")
        endif()
    elseif(type STREQUAL "PATH")
        set(${var} "${_val}" CACHE PATH "from ${PACKAGE_CONFIG_FILE}")
    else()
        set(${var} "${_val}" CACHE STRING "from ${PACKAGE_CONFIG_FILE}")
    endif()
endfunction()

# ------------------------------------------------------------
# Load configuration
# ------------------------------------------------------------

function(_loader_config_load)
    get_property(_loaded GLOBAL PROPERTY LOADER_CFG_LOADED)
    if(_loaded)
        return()
    endif()
    set_property(GLOBAL PROPERTY LOADER_CFG_LOADED TRUE)

    if(NOT EXISTS "${PACKAGE_CONFIG_FILE}")
        return()
    endif()

    file(READ "${PACKAGE_CONFIG_FILE}" _json)
    if(NOT _json)
        return()
    endif()

    _loader_json_try("${_json}" _schema _ok "schemaVersion")
    if(NOT _ok)
        message(WARNING
            "LibraryLoader: ${PACKAGE_CONFIG_FILE} has no schemaVersion; ignoring the file")
        return()
    endif()
    set_property(GLOBAL PROPERTY LOADER_CFG_JSON "${_json}")

    get_property(_specs GLOBAL PROPERTY LOADER_CFG_SETTING_SPECS)
    foreach(_spec IN LISTS _specs)
        _loader_split_spec("${_spec}" _key _var _type)
        _loader_config_apply_setting("${_key}" "${_var}" "${_type}")
    endforeach()

    string(JSON _count ERROR_VARIABLE _err LENGTH "${_json}" "packages")
    if(NOT _err STREQUAL "NOTFOUND")
        return()
    endif()
    if(_count LESS 1)
        return()
    endif()

    math(EXPR _last "${_count} - 1")
    foreach(_i RANGE 0 ${_last})
        string(JSON _name ERROR_VARIABLE _err MEMBER "${_json}" "packages" ${_i})
        if(NOT _err STREQUAL "NOTFOUND")
            continue()
        endif()

        _loader_json_try("${_json}" _method _ok "packages" "${_name}" "method")
        if(NOT _ok OR _method STREQUAL "")
            message(WARNING "LibraryLoader: package ${_name} has no method; ignoring it")
            continue()
        endif()

        if(_method STREQUAL "local")
            _loader_json_try("${_json}" _path _ok "packages" "${_name}" "path")
            if(NOT _ok OR _path STREQUAL "")
                message(WARNING "LibraryLoader: package ${_name} is local but has no path; ignoring it")
                continue()
            endif()
            file(TO_CMAKE_PATH "${_path}" _path)
        elseif(_method STREQUAL "download")
            set(_path "")
        else()
            message(WARNING
                "LibraryLoader: package ${_name} has invalid method='${_method}' "
                "(expected local/download); ignoring it")
            continue()
        endif()

        _loader_json_try("${_json}" _by _ok "packages" "${_name}" "foundBy")
        if(NOT _ok OR _by STREQUAL "")
            set(_by "config")
        endif()
        _loader_config_set_package("${_name}" "${_method}" "${_path}" "${_by}")
    endforeach()
endfunction()

_loader_config_load()

# ------------------------------------------------------------
# Toolchain
# ------------------------------------------------------------

function(_loader_toolchain_id out)
    if(MINGW)
        set(_id "mingw")
    elseif(MSVC)
        set(_id "msvc")
    else()
        set(_id "native")
    endif()
    set(${out} "${_id}" PARENT_SCOPE)
endfunction()

if(NOT TOOLCHAIN_ID)
    _loader_toolchain_id(TOOLCHAIN_ID)
endif()

option(PACKAGE_PROMPT "Show a directory picker when a dependency is not found" ON)

# ------------------------------------------------------------
# Save configuration
# ------------------------------------------------------------

function(_loader_config_save)
    if(NOT PACKAGE_CONFIG_FILE)
        return()
    endif()

    set(_json "{\n  \"schemaVersion\": 1,\n  \"settings\": {")
    set(_first TRUE)
    get_property(_specs GLOBAL PROPERTY LOADER_CFG_SETTING_SPECS)
    foreach(_spec IN LISTS _specs)
        _loader_split_spec("${_spec}" _key _var _type)

        get_property(_known GLOBAL PROPERTY "LOADER_CFG_SET_${_key}_KNOWN")
        if(_known)
            get_property(_val GLOBAL PROPERTY "LOADER_CFG_SET_${_key}")
        elseif(DEFINED ${_var})
            set(_val "${${_var}}")
        else()
            continue()
        endif()

        if(_first)
            string(APPEND _json "\n")
            set(_first FALSE)
        else()
            string(APPEND _json ",\n")
        endif()

        if(_type STREQUAL "BOOL")
            if(_val)
                string(APPEND _json "    \"${_key}\": true")
            else()
                string(APPEND _json "    \"${_key}\": false")
            endif()
        else()
            _loader_json_escape("${_val}" _escaped)
            string(APPEND _json "    \"${_key}\": \"${_escaped}\"")
        endif()
    endforeach()
    if(_first)
        string(APPEND _json "},\n")
    else()
        string(APPEND _json "\n  },\n")
    endif()

    string(APPEND _json "  \"packages\": {")
    get_property(_pkgs GLOBAL PROPERTY LOADER_CFG_PACKAGES)
    list(REMOVE_DUPLICATES _pkgs)
    list(SORT _pkgs)
    set(_first TRUE)
    foreach(_name IN LISTS _pkgs)
        get_property(_method GLOBAL PROPERTY "LOADER_CFG_${_name}_METHOD")
        if(NOT _method)
            continue()
        endif()
        get_property(_path GLOBAL PROPERTY "LOADER_CFG_${_name}_PATH")
        get_property(_by GLOBAL PROPERTY "LOADER_CFG_${_name}_BY")

        if(_first)
            string(APPEND _json "\n")
            set(_first FALSE)
        else()
            string(APPEND _json ",\n")
        endif()
        string(APPEND _json "    \"${_name}\": { \"method\": \"${_method}\"")
        if(_path)
            _loader_json_escape("${_path}" _escaped)
            string(APPEND _json ", \"path\": \"${_escaped}\"")
        endif()
        if(_by)
            string(APPEND _json ", \"foundBy\": \"${_by}\"")
        endif()
        string(APPEND _json " }")
    endforeach()
    if(_first)
        string(APPEND _json "}\n}\n")
    else()
        string(APPEND _json "\n  }\n}\n")
    endif()

    set(_write TRUE)
    if(EXISTS "${PACKAGE_CONFIG_FILE}")
        file(READ "${PACKAGE_CONFIG_FILE}" _old)
        if(_old STREQUAL _json)
            set(_write FALSE)
        endif()
    endif()

    if(_write)
        file(WRITE "${PACKAGE_CONFIG_FILE}" "${_json}")
        message(STATUS "LibraryLoader: wrote ${PACKAGE_CONFIG_FILE}")
    endif()
endfunction()

# ------------------------------------------------------------
# Auto-discovery
# ------------------------------------------------------------

function(_loader_generic_roots out)
    set(_roots "")

    if(WIN32)
        # vcpkg
        set(_vcpkg "")
        if(DEFINED ENV{VCPKG_ROOT})
            list(APPEND _vcpkg "$ENV{VCPKG_ROOT}")
        endif()
        list(APPEND _vcpkg "C:/vcpkg" "C:/dev/vcpkg" "D:/vcpkg" "D:/dev/vcpkg")
        foreach(_v IN LISTS _vcpkg)
            foreach(_t
                    x64-windows x64-windows-static
                    x64-mingw-dynamic x64-mingw-static
                    x86-windows x86-windows-static)
                list(APPEND _roots "${_v}/installed/${_t}")
            endforeach()
        endforeach()

        # MSYS2: one prefix per environment. Probe the environment that owns the
        # active compiler first, otherwise MSYSTEM when running inside an MSYS2
        # shell; the other environments follow in a fixed order.
        set(_msys "")
        if(DEFINED ENV{MSYS2_ROOT})
            list(APPEND _msys "$ENV{MSYS2_ROOT}")
        endif()
        list(APPEND _msys "C:/msys64" "D:/msys64" "E:/msys64")
        list(REMOVE_DUPLICATES _msys)

        set(_msys_envs mingw64 ucrt64 clang64 clangarm64 mingw32)
        set(_msys_preferred "")
        foreach(_compiler IN ITEMS "${CMAKE_C_COMPILER}" "${CMAKE_CXX_COMPILER}")
            if(_compiler)
                file(TO_CMAKE_PATH "${_compiler}" _compiler_path)
                if(_compiler_path MATCHES "/(mingw64|ucrt64|clang64|clangarm64|mingw32)/bin/[^/]+$")
                    set(_msys_preferred "${CMAKE_MATCH_1}")
                endif()
            endif()
        endforeach()
        if(NOT _msys_preferred AND DEFINED ENV{MSYSTEM})
            string(TOLOWER "$ENV{MSYSTEM}" _msystem)
            if(_msystem IN_LIST _msys_envs)
                set(_msys_preferred "${_msystem}")
            endif()
        endif()
        if(_msys_preferred)
            list(INSERT _msys_envs 0 "${_msys_preferred}")
            list(REMOVE_DUPLICATES _msys_envs)
        endif()

        foreach(_m IN LISTS _msys)
            foreach(_e IN LISTS _msys_envs)
                list(APPEND _roots "${_m}/${_e}")
            endforeach()
        endforeach()
    endif()

    if(UNIX)
        list(APPEND _roots "/usr/local" "/usr" "/opt/homebrew" "/opt/local")
    endif()

    if(CMAKE_PREFIX_PATH)
        list(APPEND _roots ${CMAKE_PREFIX_PATH})
    endif()
    if(DEFINED ENV{CONDA_PREFIX})
        list(APPEND _roots "$ENV{CONDA_PREFIX}")
    endif()

    list(REMOVE_DUPLICATES _roots)
    set(${out} "${_roots}" PARENT_SCOPE)
endfunction()

# True when the root ships a CMake package config for <name> under lib/ or
# share/ (lib/cmake/<Name>/<Name>Config.cmake, <name>-config.cmake,
# lib/<name>/cmake/..., share/cmake/...). Such a config file is what MSYS2
# packages (and CMake-built installs) install, so it is authoritative.
function(_loader_cmake_config_name_matches config_file name out)
    get_filename_component(_filename "${config_file}" NAME)
    string(TOLOWER "${_filename}" _filename)
    if(NOT _filename MATCHES "config\\.cmake$")
        set(${out} FALSE PARENT_SCOPE)
        return()
    endif()

    # OpenSSLConfig.cmake -> "openssl", fmt-config.cmake -> "fmt"
    string(REGEX REPLACE "config\\.cmake$" "" _config_name "${_filename}")
    string(REGEX REPLACE "-$" "" _config_name "${_config_name}")
    string(TOUPPER "${_config_name}" _normalized)
    string(REPLACE "-" "_" _normalized "${_normalized}")
    string(REPLACE "_" "" _normalized "${_normalized}")
    string(TOUPPER "${name}" _want)
    string(REPLACE "-" "_" _want "${_want}")
    string(REPLACE "_" "" _want "${_want}")
    if(_normalized STREQUAL _want)
        set(${out} TRUE PARENT_SCOPE)
    else()
        set(${out} FALSE PARENT_SCOPE)
    endif()
endfunction()

function(_loader_has_cmake_config name root out)
    set(${out} FALSE PARENT_SCOPE)
    foreach(_pattern
            "${root}/lib/cmake/*/*.cmake"
            "${root}/lib64/cmake/*/*.cmake"
            "${root}/lib/*/cmake/*.cmake"
            "${root}/lib/*/cmake/*/*.cmake"
            "${root}/share/cmake/*/*.cmake")
        file(GLOB _configs "${_pattern}")
        foreach(_config IN LISTS _configs)
            _loader_cmake_config_name_matches("${_config}" "${name}" _match)
            if(_match)
                set(${out} TRUE PARENT_SCOPE)
                return()
            endif()
        endforeach()
    endforeach()
endfunction()

# Check whether a candidate root looks like a usable package install:
#   - a CMake package config for the package under lib/ or share/ matches, or
#   - at least one PKG_LOCATE_HEADER location exists (the value may be a list of
#     alternatives) and, when PKG_LOCATE_GLOBS is set, at least one file matches.
function(_loader_probe_root root out)
    if(PKG_NAME)
        _loader_has_cmake_config("${PKG_NAME}" "${root}" _has_config)
        if(_has_config)
            set(${out} TRUE PARENT_SCOPE)
            return()
        endif()
    endif()

    set(_ok FALSE)
    foreach(_header IN LISTS PKG_LOCATE_HEADER)
        if(_header AND EXISTS "${root}/${_header}")
            set(_ok TRUE)
            break()
        endif()
    endforeach()
    if(_ok AND PKG_LOCATE_GLOBS)
        set(_ok FALSE)
        foreach(_glob IN LISTS PKG_LOCATE_GLOBS)
            file(GLOB _hit "${root}/${_glob}")
            if(_hit)
                set(_ok TRUE)
                break()
            endif()
        endforeach()
    endif()
    set(${out} ${_ok} PARENT_SCOPE)
endfunction()

function(_loader_discover out_root out_searched)
    _loader_generic_roots(_roots)
    if(PKG_SEARCH_ROOTS)
        list(APPEND _roots ${PKG_SEARCH_ROOTS})
    endif()
    list(REMOVE_DUPLICATES _roots)

    set(_searched "")
    set(_found "")
    foreach(_root IN LISTS _roots)
        if(NOT _root OR NOT IS_DIRECTORY "${_root}")
            continue()
        endif()
        file(TO_CMAKE_PATH "${_root}" _root)
        list(APPEND _searched "${_root}")

        _loader_probe_root("${_root}" _ok)
        if(_ok)
            set(_found "${_root}")
            break()
        endif()
    endforeach()

    set(${out_root} "${_found}" PARENT_SCOPE)
    set(${out_searched} "${_searched}" PARENT_SCOPE)
endfunction()

# ------------------------------------------------------------
# Recipe lookup
# ------------------------------------------------------------

# Package names are case-insensitive everywhere: a recipe directory matches its
# name regardless of case ("ICU" finds "icu"), on every platform.
function(_loader_find_recipe name out)
    set(${out} "" PARENT_SCOPE)
    string(TOLOWER "${name}" _name_lower)

    foreach(_dir IN LISTS PACKAGE_DIRS LOADER_PACKAGE_DIR)
        if(NOT _dir OR NOT IS_DIRECTORY "${_dir}")
            continue()
        endif()

        file(GLOB _entries LIST_DIRECTORIES true "${_dir}/*")
        foreach(_entry IN LISTS _entries)
            if(NOT IS_DIRECTORY "${_entry}" OR NOT EXISTS "${_entry}/package.cmake")
                continue()
            endif()
            get_filename_component(_entry_name "${_entry}" NAME)
            string(TOLOWER "${_entry_name}" _entry_lower)
            if(_entry_lower STREQUAL _name_lower)
                set(${out} "${_entry}/package.cmake" PARENT_SCOPE)
                return()
            endif()
        endforeach()
    endforeach()
endfunction()

# Real spelling of a package name, taken from its recipe directory. Empty when
# the package has no recipe (a find_package() fallback keeps the given name).
function(_loader_canonical_name name out)
    set(${out} "" PARENT_SCOPE)
    _loader_find_recipe("${name}" _recipe)
    if(NOT _recipe)
        return()
    endif()
    get_filename_component(_recipe_dir "${_recipe}" DIRECTORY)
    get_filename_component(_recipe_name "${_recipe_dir}" NAME)
    set(${out} "${_recipe_name}" PARENT_SCOPE)
endfunction()

# Windows path to the form an MSYS/Cygwin shell understands: "D:\x" -> "/d/x".
# Paths without a drive letter only get forward slashes.
function(_loader_posix_path input out)
    string(REPLACE "\\" "/" _path "${input}")
    if(_path MATCHES "^([A-Za-z]):/(.*)$")
        string(TOLOWER "${CMAKE_MATCH_1}" _drive)
        set(_path "/${_drive}/${CMAKE_MATCH_2}")
    endif()
    set(${out} "${_path}" PARENT_SCOPE)
endfunction()

# ------------------------------------------------------------
# Directory picker (internal)
# ------------------------------------------------------------

# On cancel out is an empty string; otherwise it is the selected package root.
function(_loader_show_picker name probe initial out)
    set(${out} "" PARENT_SCOPE)

    if(NOT WIN32)
        message(STATUS "ask_package_path(${name}): non-Windows platform, skipping picker")
        return()
    endif()

    if(NOT EXISTS "${PACKAGE_PICKER}")
        message(WARNING "ask_package_path(${name}): picker script not found: ${PACKAGE_PICKER}")
        return()
    endif()

    find_program(_loader_powershell NAMES powershell pwsh)
    if(NOT _loader_powershell)
        message(WARNING "ask_package_path(${name}): PowerShell not found, cannot show picker")
        return()
    endif()

    set(_result "${CMAKE_BINARY_DIR}/_pkg/select-path-${name}.json")
    file(MAKE_DIRECTORY "${CMAKE_BINARY_DIR}/_pkg")
    file(REMOVE "${_result}")

    set(_cmd "${_loader_powershell}"
            -NoProfile -STA -ExecutionPolicy Bypass
            -File "${PACKAGE_PICKER}"
            -Package "${name}")
    if(probe)
        # PKG_LOCATE_HEADER may list alternative locations; the picker only
        # needs one probe path.
        list(GET probe 0 _probe)
        list(APPEND _cmd -Probe "${_probe}")
    endif()
    if(initial)
        list(APPEND _cmd -Initial "${initial}")
    endif()
    list(APPEND _cmd -ResultFile "${_result}")

    execute_process(
        COMMAND ${_cmd}
        RESULT_VARIABLE _rc
        OUTPUT_VARIABLE _out
        ERROR_VARIABLE _err
        TIMEOUT 900)

    if(NOT EXISTS "${_result}")
        message(WARNING
            "ask_package_path(${name}): picker returned nothing (rc=${_rc}), treating as canceled")
        return()
    endif()

    file(READ "${_result}" _json)
    _loader_json_try("${_json}" _path _ok "path")
    if(NOT _ok)
        message(WARNING "ask_package_path(${name}): cannot parse picker result ${_json}")
        return()
    endif()

    if(_path AND IS_DIRECTORY "${_path}")
        file(TO_CMAKE_PATH "${_path}" _path)
        set(${out} "${_path}" PARENT_SCOPE)
    endif()
endfunction()

# ------------------------------------------------------------
# Ask for a package path
# ------------------------------------------------------------

# Resolve a package path: JSON table -> auto-discovery -> picker.
#   ask_package_path(<name> <out_ok> <out_path>)
#   out_ok:  1 = success (out_path is the package root); 0 = canceled/not found
#   out_path: selected directory on success, empty on failure
function(ask_package_path name out_ok out_path)
    set(${out_ok} 0 PARENT_SCOPE)
    set(${out_path} "" PARENT_SCOPE)

    # 1) Table lookup: a local path already stored in the configuration file.
    _loader_config_get_package("${name}" _method _saved)
    if(_method STREQUAL "local" AND _saved)
        if(IS_DIRECTORY "${_saved}")
            message(STATUS "ask_package_path(${name}): using path from config: ${_saved}")
            set(${out_ok} 1 PARENT_SCOPE)
            set(${out_path} "${_saved}" PARENT_SCOPE)
            return()
        endif()
        message(WARNING
            "LibraryLoader: configured path for ${name} does not exist (${_saved}); probing again")
    endif()

    # 2) Auto-discover locally installed libraries.
    _loader_discover(_found _searched)
    if(_found)
        message(STATUS "ask_package_path(${name}): auto-detected ${_found}")
        _loader_config_set_package("${name}" "local" "${_found}" "auto")
        _loader_config_save()
        set(${out_ok} 1 PARENT_SCOPE)
        set(${out_path} "${_found}" PARENT_SCOPE)
        return()
    endif()

    # 3) Show the picker dialog.
    if(NOT PACKAGE_PROMPT)
        return()
    endif()

    set(_initial "")
    foreach(_d IN LISTS _searched)
        if(IS_DIRECTORY "${_d}")
            set(_initial "${_d}")
            break()
        endif()
    endforeach()

    _loader_show_picker("${name}" "${PKG_LOCATE_HEADER}" "${_initial}" _picked)
    if(_picked)
        message(STATUS "ask_package_path(${name}): using selected directory ${_picked}")
        _loader_config_set_package("${name}" "local" "${_picked}" "user")
        _loader_config_save()
        set(${out_ok} 1 PARENT_SCOPE)
        set(${out_path} "${_picked}" PARENT_SCOPE)
    endif()
endfunction()
