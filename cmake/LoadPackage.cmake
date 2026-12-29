# Package loading core: load_package(<name> <min> <max>) / link_packages() /
# copy_package_dlls().
# Normally included through LibraryLoader.cmake; it can also be included directly.
#
# Layout:
#   cmake/packages/<name>/package.cmake      package recipe
#   cmake/packages/<name>/<platform>.cmake   platform override (optional)
#   cmake/methods/<method>.cmake             install method (prebuilt / source_build)
#   <PACKAGE_CACHE_DIR>/<name>-<toolchain>/  package cache (with a .ready marker)
#   <PACKAGE_CACHE_DIR>/_work/<name>-<toolchain>/  download and build work directory
#
# Loading order:
#   config/auto-discovery/picker -> recipe -> method selection -> download/build
#   and install -> pkg_<name>_declare()

include_guard(GLOBAL)

# Configuration, auto-discovery and path lookup live in PackageConfig.cmake.
if(NOT COMMAND ask_package_path)
    include("${CMAKE_CURRENT_LIST_DIR}/PackageConfig.cmake")
endif()

# Package dependencies (PKG_DEPENDS) are resolved by a preprocessed graph.
if(NOT COMMAND _loader_depgraph_ensure)
    include("${CMAKE_CURRENT_LIST_DIR}/DependencyGraph.cmake")
endif()

# VS Code IntelliSense is generated automatically after loading (internal module).
if(NOT COMMAND _loader_generate_intellisense)
    include("${CMAKE_CURRENT_LIST_DIR}/Intellisense.cmake")
endif()

option(DOWNLOAD_PROGRESS "Show download progress for third-party packages" ON)

if(NOT DEFINED GITHUB_MIRROR)
    set(GITHUB_MIRROR "https://fastgit.cc/" CACHE STRING
        "Prefix mirror for GitHub downloads (empty to use the original URLs)")
endif()

# Load the prerequisites a package declares with PKG_DEPENDS, in the order the
# preprocessed dependency graph provides (transitive, dependencies first).
function(_loader_load_prerequisites name)
    _loader_depgraph_prereqs("${name}" _prerequisites)
    foreach(_prerequisite IN LISTS _prerequisites)
        get_property(_loaded GLOBAL PROPERTY LOADER_LOADED_PACKAGES)
        if("${_prerequisite}" IN_LIST _loaded)
            continue()
        endif()
        message(STATUS "load_package(${name}): loading dependency ${_prerequisite}")
        load_package("${_prerequisite}" NONE NONE)
    endforeach()
endfunction()

# Detect Windows removable/network drives. They are extremely slow for many
# small files, which matters when extracting package archives.
function(_loader_slow_drive path out)
    set(${out} FALSE PARENT_SCOPE)
    if(NOT WIN32)
        return()
    endif()
    string(REGEX MATCH "^[A-Za-z]:" _drive "${path}")
    if(NOT _drive)
        return()
    endif()
    execute_process(
        COMMAND fsutil fsinfo drivetype "${_drive}"
        RESULT_VARIABLE _rc
        OUTPUT_VARIABLE _type
        ERROR_QUIET)
    if(_rc EQUAL 0 AND _type MATCHES "Removable Drive|Network Drive")
        set(${out} TRUE PARENT_SCOPE)
    endif()
endfunction()

# Default cache location: project-local 3rdparty on fixed drives, a local user
# cache on removable/network drives (so extraction and builds happen on the fast
# local disk instead of a USB stick).
function(_loader_default_cache_dir out)
    set(_dir "${CMAKE_SOURCE_DIR}/3rdparty")
    _loader_slow_drive("${CMAKE_SOURCE_DIR}" _slow)
    if(_slow)
        if(WIN32)
            if(DEFINED ENV{LOCALAPPDATA})
                set(_dir "$ENV{LOCALAPPDATA}/LibraryLoader/packages")
            elseif(DEFINED ENV{USERPROFILE})
                set(_dir "$ENV{USERPROFILE}/AppData/Local/LibraryLoader/packages")
            endif()
        elseif(APPLE AND DEFINED ENV{HOME})
            set(_dir "$ENV{HOME}/Library/Caches/LibraryLoader/packages")
        elseif(DEFINED ENV{HOME})
            set(_dir "$ENV{HOME}/.cache/LibraryLoader/packages")
        endif()
    endif()
    file(TO_CMAKE_PATH "${_dir}" _dir)
    set(${out} "${_dir}" PARENT_SCOPE)
endfunction()

# Package cache root: <project>/3rdparty on normal drives; a local user cache on
# removable/network drives. Override with -DPACKAGE_CACHE_DIR=...
_loader_default_cache_dir(_loader_cache_default)
if(NOT DEFINED PACKAGE_CACHE_DIR)
    set(PACKAGE_CACHE_DIR "${_loader_cache_default}" CACHE PATH "Package cache root directory")
else()
    file(TO_CMAKE_PATH "${PACKAGE_CACHE_DIR}" _loader_cache_current)
    if(_loader_cache_current STREQUAL "${CMAKE_SOURCE_DIR}/3rdparty"
       AND NOT _loader_cache_default STREQUAL "${CMAKE_SOURCE_DIR}/3rdparty")
        message(STATUS
            "LibraryLoader: project drive is slow (removable/network); using cache ${_loader_cache_default}")
        set(PACKAGE_CACHE_DIR "${_loader_cache_default}" CACHE PATH "Package cache root directory" FORCE)
        set_property(GLOBAL PROPERTY "LOADER_CFG_SET_packageCacheDir" "${PACKAGE_CACHE_DIR}")
        set_property(GLOBAL PROPERTY "LOADER_CFG_SET_packageCacheDir_KNOWN" TRUE)
    endif()
endif()

# Additional recipe directories (semicolon-separated), searched before the
# built-in cmake/packages:
#   set(PACKAGE_DIRS "path/to/packages")  or  -DPACKAGE_DIRS=...
# Not set here so that a caller-provided normal variable is not overwritten.

set(LOADER_PACKAGE_DIR "${CMAKE_CURRENT_LIST_DIR}/packages" CACHE INTERNAL "Built-in package recipe directory")
set(LOADER_METHOD_DIR "${CMAKE_CURRENT_LIST_DIR}/methods" CACHE INTERNAL "Install method directory")

# ------------------------------------------------------------
# Platform
# ------------------------------------------------------------

# Platform id: selects packages/<name>/<platform>.cmake
function(package_platform out)
    if(CYGWIN)
        set(_p windows-msys)
    elseif(WIN32 AND MINGW)
        set(_p windows-mingw)
    elseif(WIN32 AND MSVC)
        set(_p windows-msvc)
    elseif(APPLE)
        set(_p darwin)
    elseif(UNIX)
        set(_p linux)
    else()
        message(FATAL_ERROR "package_platform: unsupported platform")
    endif()
    set(${out} "${_p}" PARENT_SCOPE)
endfunction()

# ------------------------------------------------------------
# Download and extraction (shared by methods)
# ------------------------------------------------------------

# Prefix github.com URLs with the mirror; mirrored URLs come before the originals.
function(mirror_urls out)
    set(_mirrored "")
    foreach(_u IN LISTS ARGN)
        if(GITHUB_MIRROR AND _u MATCHES "^https://github\\.com/")
            list(APPEND _mirrored "${GITHUB_MIRROR}${_u}")
        endif()
    endforeach()
    set(${out} ${_mirrored} ${ARGN} PARENT_SCOPE)
endfunction()

# Resolve the download/install method of a package. Prebuilt archives win over
# source builds when both are available; an explicit PKG_METHOD always wins.
function(_loader_package_method out)
    if(PKG_METHOD)
        set(${out} "${PKG_METHOD}" PARENT_SCOPE)
        return()
    endif()
    if(PKG_PREBUILT_URLS)
        set(${out} "prebuilt" PARENT_SCOPE)
        return()
    endif()
    if(PKG_BUILD_SYSTEM)
        set(${out} "source_build" PARENT_SCOPE)
        return()
    endif()
    if(PKG_SOURCE_URLS)
        # A source archive without a build system cannot be installed: such
        # packages must set PKG_METHOD headers explicitly.
        set(${out} "" PARENT_SCOPE)
        return()
    endif()
    if(PKG_URLS)
        # Backward compatibility for recipes that still use the old single URL
        # list: without a build system it was the prebuilt list.
        set(${out} "prebuilt" PARENT_SCOPE)
        return()
    endif()
    set(${out} "" PARENT_SCOPE)
endfunction()

# URLs belonging to the selected method. PKG_SOURCE_URLS holds source archives
# (also used by the headers method), PKG_PREBUILT_URLS holds prebuilt archives.
# The legacy PKG_URLS is still accepted as a fallback.
function(_loader_method_urls method out)
    set(_urls "")
    if(method STREQUAL "prebuilt")
        if(PKG_PREBUILT_URLS)
            set(_urls "${PKG_PREBUILT_URLS}")
        else()
            set(_urls "${PKG_URLS}")
        endif()
    elseif(NOT method STREQUAL "find")
        if(PKG_SOURCE_URLS)
            set(_urls "${PKG_SOURCE_URLS}")
        else()
            set(_urls "${PKG_URLS}")
        endif()
    endif()
    set(${out} "${_urls}" PARENT_SCOPE)
endfunction()

# Some distributions (MSYS2) put C runtime headers (pthread.h, wchar.h) in the
# same include root as the package. When compiling with MinGW and linking
# against MinGW's own C runtime, those directories must come after the
# compiler's system headers; otherwise pthread.h/wchar.h shadow the active
# toolchain's headers and the symbols do not match the runtime being linked
# (for example __imp_wcsrtombs or pthread_cond_timedwait64).
function(demote_runtime_includes)
    if(NOT MINGW)
        return()
    endif()

    foreach(_t IN LISTS ARGN)
        if(NOT TARGET "${_t}")
            continue()
        endif()

        get_target_property(_incs "${_t}" INTERFACE_INCLUDE_DIRECTORIES)
        if(NOT _incs)
            continue()
        endif()

        set(_keep "")
        foreach(_dir IN LISTS _incs)
            if(EXISTS "${_dir}/pthread.h")
                get_property(_demoted GLOBAL PROPERTY LOADER_DEMOTED_INCLUDE_DIRS)
                if(NOT "${_dir}" IN_LIST _demoted)
                    add_compile_options("-idirafter" "${_dir}")
                    # The directory is removed from INTERFACE_INCLUDE_DIRECTORIES;
                    # remember it for the generated IntelliSense configuration.
                    set_property(GLOBAL APPEND PROPERTY LOADER_DEMOTED_INCLUDE_DIRS "${_dir}")
                    message(STATUS "demote_runtime_includes: -idirafter ${_dir}")
                endif()
            else()
                list(APPEND _keep "${_dir}")
            endif()
        endforeach()
        set_target_properties("${_t}" PROPERTIES
            INTERFACE_INCLUDE_DIRECTORIES "${_keep}")
    endforeach()
endfunction()

# Register DLLs from a package directory as runtime dependencies (used by
# copy_package_dlls / install_layout). Arguments are glob expressions, e.g.
# register_package_dlls("${PKG_PREFIX}/bin/*.dll").
function(register_package_dlls)
    set(_found "")
    foreach(_pattern IN LISTS ARGN)
        file(GLOB _glob ${_pattern})
        if(_glob)
            list(APPEND _found ${_glob})
        endif()
    endforeach()
    if(_found)
        list(REMOVE_DUPLICATES _found)
        # Several packages can legitimately ship the same runtime dependency
        # (for example a shared libgcc or a transitive DLL). Register each DLL
        # only once so the copy commands do not repeat work.
        get_property(_registered GLOBAL PROPERTY PACKAGE_DLLS)
        set(_new "")
        foreach(_dll IN LISTS _found)
            if(NOT "${_dll}" IN_LIST _registered)
                list(APPEND _new "${_dll}")
            endif()
        endforeach()
        if(NOT _new)
            return()
        endif()
        list(LENGTH _new _dll_count)
        message(STATUS "register_package_dlls: ${_dll_count} DLL(s) registered")
        foreach(_dll IN LISTS _new)
            message(VERBOSE "register_package_dlls: ${_dll}")
        endforeach()
        set_property(GLOBAL APPEND PROPERTY PACKAGE_DLLS ${_new})
    endif()
endfunction()

# Register a runtime support directory (for example fontconfig's etc/fonts).
# copy_package_dlls() copies the directory contents next to the executable, so a
# DLL that resolves its configuration relative to its own location finds it.
# destination is relative to the executable directory and may be empty for ".".
function(register_package_runtime_dir source_dir destination)
    if(NOT IS_DIRECTORY "${source_dir}")
        return()
    endif()
    if("${destination}" STREQUAL "")
        set(destination ".")
    endif()
    get_property(_dirs GLOBAL PROPERTY PACKAGE_RUNTIME_DIRS)
    set(_entry "${source_dir}|${destination}")
    if(NOT "${_entry}" IN_LIST _dirs)
        set_property(GLOBAL APPEND PROPERTY PACKAGE_RUNTIME_DIRS "${_entry}")
        message(STATUS "register_package_runtime_dir: ${source_dir} -> ${destination}")
    endif()
endfunction()

# Download the first usable archive from PKG_DOWNLOAD_URLS into out_archive.
function(_loader_download out_archive)
    if(NOT PKG_DOWNLOAD_URLS)
        message(FATAL_ERROR "load_package(${PKG_NAME}): PKG_DOWNLOAD_URLS is not set")
    endif()

    set(_timeout 300)
    if(PKG_DOWNLOAD_TIMEOUT)
        set(_timeout "${PKG_DOWNLOAD_TIMEOUT}")
    endif()

    if(ARIA2C)
        set(_aria2c "${ARIA2C}")
    else()
        find_program(_aria2c NAMES aria2c)
    endif()

    set(_archive "${PKG_WORK_DIR}/archive")
    if(NOT EXISTS "${_archive}")
        # Move archives left by older versions (build/_pkg) into the new work
        # directory so they do not need to be downloaded again.
        foreach(_legacy_dir
                "${CMAKE_BINARY_DIR}/_pkg/${PKG_NAME}-${TOOLCHAIN_ID}"
                "${CMAKE_BINARY_DIR}/_pkg/${PKG_NAME}")
            if(EXISTS "${_legacy_dir}/archive")
                file(MAKE_DIRECTORY "${PKG_WORK_DIR}")
                file(COPY "${_legacy_dir}/archive" DESTINATION "${PKG_WORK_DIR}")
                if(EXISTS "${_legacy_dir}/archive.ok")
                    file(COPY "${_legacy_dir}/archive.ok" DESTINATION "${PKG_WORK_DIR}")
                endif()
                message(STATUS "load_package(${PKG_NAME}): migrated downloaded archive from ${_legacy_dir}")
                break()
            endif()
        endforeach()
    endif()
    if(EXISTS "${_archive}" AND NOT EXISTS "${_archive}.ok")
        # Archive left by an older run (or an interrupted download): validate it
        # once before deciding to reuse or download again.
        execute_process(
            COMMAND "${CMAKE_COMMAND}" -E tar -tf "${_archive}"
            RESULT_VARIABLE _archive_check
            OUTPUT_QUIET
            ERROR_QUIET)
        if(_archive_check EQUAL 0)
            file(TOUCH "${_archive}.ok")
            message(STATUS "load_package(${PKG_NAME}): existing archive verified; reusing it")
        endif()
    endif()
    if(EXISTS "${_archive}" AND EXISTS "${_archive}.ok")
        file(SIZE "${_archive}" _archive_bytes)
        _loader_human_size("${_archive_bytes}" _archive_size)
        message(STATUS "load_package(${PKG_NAME}): reusing downloaded archive (${_archive_size})")
        if(PKG_DOWNLOAD_URLS)
            list(GET PKG_DOWNLOAD_URLS 0 _reuse_url)
            get_filename_component(_reuse_name "${_reuse_url}" NAME)
            set_property(GLOBAL PROPERTY "LOADER_ARCHIVE_NAME_${PKG_NAME}" "${_reuse_name}")
        endif()
        set(${out_archive} "${_archive}" PARENT_SCOPE)
        return()
    endif()
    mirror_urls(_urls ${PKG_DOWNLOAD_URLS})

    set(_failed "")
    foreach(_url IN LISTS _urls)
        get_filename_component(_url_name "${_url}" NAME)
        file(REMOVE "${_archive}" "${_archive}.aria2" "${_archive}.ok")
        message(STATUS "load_package(${PKG_NAME}): downloading ${_url}")

        set(_got FALSE)
        if(_aria2c)
            execute_process(
                COMMAND "${_aria2c}"
                        --no-conf --quiet=true --summary-interval=0
                        --allow-overwrite=true --auto-file-renaming=false
                        --file-allocation=none --console-log-level=error
                        --connect-timeout=30 --timeout=60 --max-tries=2
                        -x 16 -s 16 -k 1M
                        --show-console-readout=false
                        -d "${PKG_WORK_DIR}" -o archive
                        "${_url}"
                RESULT_VARIABLE _rc
                ERROR_VARIABLE _err)
            if(_rc EQUAL 0 AND EXISTS "${_archive}")
                set(_got TRUE)
            else()
                message(STATUS "load_package(${PKG_NAME}): aria2c failed (rc=${_rc}), falling back to file(DOWNLOAD)")
                string(APPEND _failed "  ${_url}\n    aria2c rc=${_rc} ${_err}\n")
            endif()
        endif()

        if(NOT _got)
            if(DOWNLOAD_PROGRESS)
                set(_progress SHOW_PROGRESS)
            else()
                set(_progress "")
            endif()
            file(DOWNLOAD "${_url}" "${_archive}"
                TIMEOUT ${_timeout}
                INACTIVITY_TIMEOUT 60
                ${_progress}
                STATUS _st)
            list(GET _st 0 _code)
            if(_code EQUAL 0)
                set(_got TRUE)
            else()
                list(GET _st 1 _msg)
                string(APPEND _failed "  ${_url}\n    ${_msg}\n")
            endif()
        endif()

        if(_got)
            file(SIZE "${_archive}" _archive_bytes)
            _loader_human_size("${_archive_bytes}" _archive_size)
            set_property(GLOBAL PROPERTY "LOADER_ARCHIVE_NAME_${PKG_NAME}" "${_url_name}")
            message(STATUS "load_package(${PKG_NAME}): downloaded ${_archive_size}")
            file(TOUCH "${_archive}.ok")
            set(${out_archive} "${_archive}" PARENT_SCOPE)
            return()
        endif()
        file(REMOVE "${_archive}")
    endforeach()

    message(FATAL_ERROR
        "load_package(${PKG_NAME}): all download URLs failed\n${_failed}")
endfunction()

# Extract an archive: apply PKG_EXTRACT_PREFIX / PKG_EXTRACT_PATHS, otherwise
# strip the single top-level directory. The result is written to out_root.
function(_loader_extract archive out_root)
    set(_extract "${PKG_WORK_DIR}/extract")
    file(REMOVE_RECURSE "${_extract}")
    file(MAKE_DIRECTORY "${_extract}")
    get_property(_archive_name GLOBAL PROPERTY "LOADER_ARCHIVE_NAME_${PKG_NAME}")
    if(NOT _archive_name)
        get_filename_component(_archive_name "${archive}" NAME)
    endif()
    message(STATUS "load_package(${PKG_NAME}): extracting ${_archive_name}")
    message(VERBOSE "load_package(${PKG_NAME}): extraction directory ${_extract}")

    set(_top "")
    string(TIMESTAMP _extract_start "%s")

    if(PKG_EXTRACT_PATHS)
        # List the archive once to find its top-level directory, then extract only
        # the selected subtrees. This avoids unpacking unused sources (for example
        # Boost's libs/, tools/ and docs).
        if(PKG_EXTRACT_PREFIX)
            set(_top "${PKG_EXTRACT_PREFIX}")
        else()
            execute_process(
                COMMAND "${CMAKE_COMMAND}" -E tar -tf "${archive}"
                RESULT_VARIABLE _list_rc
                OUTPUT_VARIABLE _entries
                ERROR_VARIABLE _list_err)
            if(_list_rc EQUAL 0 AND _entries)
                string(REPLACE "\r\n" "\n" _entries "${_entries}")
                string(REGEX MATCH "^[^\n/]+" _top "${_entries}")
            endif()
        endif()

        set(_members "")
        foreach(_path IN LISTS PKG_EXTRACT_PATHS)
            if(_top)
                list(APPEND _members "${_top}/${_path}")
            else()
                list(APPEND _members "${_path}")
            endif()
        endforeach()

        message(STATUS "load_package(${PKG_NAME}): extracting selected paths: ${_members} (this may take a while)")
        execute_process(
            COMMAND "${CMAKE_COMMAND}" -E tar -xf "${archive}" ${_members}
            WORKING_DIRECTORY "${_extract}"
            RESULT_VARIABLE _rc
            OUTPUT_VARIABLE _out
            ERROR_VARIABLE _err)
    else()
        execute_process(
            COMMAND "${CMAKE_COMMAND}" -E tar -xf "${archive}"
            WORKING_DIRECTORY "${_extract}"
            RESULT_VARIABLE _rc
            OUTPUT_VARIABLE _out
            ERROR_VARIABLE _err)

        if(NOT _rc EQUAL 0)
            find_program(_tar NAMES tar)
            if(_tar)
                execute_process(
                    COMMAND "${_tar}" -xf "${archive}"
                    WORKING_DIRECTORY "${_extract}"
                    RESULT_VARIABLE _rc
                    OUTPUT_VARIABLE _out
                    ERROR_VARIABLE _err)
            endif()
        endif()
    endif()

    if(NOT _rc EQUAL 0)
        message(FATAL_ERROR
            "load_package(${PKG_NAME}): extraction failed\n${_out}\n${_err}")
    endif()

    if(PKG_EXTRACT_PREFIX)
        set(_root "${_extract}/${PKG_EXTRACT_PREFIX}")
    elseif(PKG_EXTRACT_PATHS AND _top)
        set(_root "${_extract}/${_top}")
    else()
        set(_root "${_extract}")
        file(GLOB _topdirs "${_extract}/*")
        list(LENGTH _topdirs _count)
        if(_count EQUAL 1 AND IS_DIRECTORY "${_topdirs}")
            set(_root "${_topdirs}")
        endif()
    endif()

    if(NOT IS_DIRECTORY "${_root}")
        message(FATAL_ERROR "load_package(${PKG_NAME}): extraction directory does not exist: ${_root}")
    endif()

    string(TIMESTAMP _extract_end "%s")
    math(EXPR _extract_elapsed "${_extract_end} - ${_extract_start}")
    message(STATUS "load_package(${PKG_NAME}): extracted to ${_root} (${_extract_elapsed}s)")
    set(${out_root} "${_root}" PARENT_SCOPE)
endfunction()

# ------------------------------------------------------------
# Register loaded packages
# ------------------------------------------------------------

# Record a loaded package and its imported targets for link_packages().
function(_loader_register name)
    set_property(GLOBAL APPEND PROPERTY LOADER_LOADED_PACKAGES "${name}")
    if(PKG_TARGETS)
        set_property(GLOBAL PROPERTY "LOADER_TARGETS_${name}" "${PKG_TARGETS}")
    endif()
    # Remember where the package lives: recipes of packages that depend on it can
    # point their build steps at it (for example -DOPENSSL_ROOT_DIR=<prefix>).
    set_property(GLOBAL PROPERTY "LOADER_PACKAGE_PREFIX_${name}" "${PKG_PREFIX}")
endfunction()

# ------------------------------------------------------------
# Automatic download
# ------------------------------------------------------------

# Download and build/install a package. The recipe must be loaded; when called
# directly this function loads the recipe itself.
function(download_package name)
    _loader_find_recipe("${name}" _recipe)
    if(NOT _recipe)
        message(FATAL_ERROR "download_package(${name}): package recipe not found")
    endif()
    get_filename_component(_recipe_dir "${_recipe}" DIRECTORY)

    set(PKG_NAME "${name}")
    set(PKG_PREFIX   "${PACKAGE_CACHE_DIR}/${name}-${TOOLCHAIN_ID}")
    set(PKG_WORK_DIR "${PACKAGE_CACHE_DIR}/_work/${name}-${TOOLCHAIN_ID}")

    # configure/make scripts (ICU's in particular) split paths at spaces, so a
    # cache path with spaces is mapped to a space-free alias (8.3 short name or
    # subst virtual drive) for the whole download/build/install step.
    if(PKG_PREFIX MATCHES " " OR PKG_WORK_DIR MATCHES " ")
        file(MAKE_DIRECTORY "${PACKAGE_CACHE_DIR}")
        _loader_space_free_path("${PACKAGE_CACHE_DIR}" _loader_safe_cache _loader_safe_kind)
        if(NOT _loader_safe_cache MATCHES " ")
            string(REGEX REPLACE "/+$" "" _loader_safe_cache "${_loader_safe_cache}")
            set(PKG_PREFIX "${_loader_safe_cache}/${name}-${TOOLCHAIN_ID}")
            set(PKG_WORK_DIR "${_loader_safe_cache}/_work/${name}-${TOOLCHAIN_ID}")
            message(STATUS
                "download_package(${name}): cache path contains spaces, building through "
                "${_loader_safe_cache} (${_loader_safe_kind} path)")
        endif()
    endif()

    set(PKG_METHOD "")
    set(PKG_URLS "")
    set(PKG_SOURCE_URLS "")
    set(PKG_PREBUILT_URLS "")
    set(PKG_COPY "")
    set(PKG_TARGETS "")
    set(PKG_FIND_VARS "")
    set(PKG_DEPENDS "")
    set(PKG_BUILD_SYSTEM "")
    set(PKG_CMAKE_ARGS "")
    set(PKG_OPENSSL_TARGET "")
    set(PKG_EXTRACT_PREFIX "")
    set(PKG_SOURCE_SUBDIR "")
    set(PKG_DOWNLOAD_TIMEOUT 300)
    set(PKG_AUTO_DOWNLOAD "")
    set(PKG_SEARCH_ROOTS "")
    set(PKG_LOCATE_HEADER "")
    set(PKG_LOCATE_GLOBS "")
    set(PKG_EXTRACT_PATHS "")
    set(PKG_CONFIGURE_COMMAND "")
    set(PKG_HEADERS "")
    set(PKG_MAKE_SHELL "")
    set(PKG_CMAKE_TEMPLATE "")

    include("${_recipe}")

    package_platform(_platform)
    if(EXISTS "${_recipe_dir}/${_platform}.cmake")
        include("${_recipe_dir}/${_platform}.cmake")
    endif()

    # Prerequisites first: a download/build may need their headers and libraries.
    _loader_load_prerequisites("${name}")

    if(EXISTS "${PKG_PREFIX}/.ready")
        message(STATUS "download_package(${name}): already installed at ${PKG_PREFIX}")
        return()
    endif()

    string(TIMESTAMP _download_start "%s")

    _loader_package_method(_method)
    _loader_method_urls("${_method}" _urls)
    if(NOT _method)
        message(FATAL_ERROR
            "download_package(${name}): no install method available\n"
            "  provide PKG_PREBUILT_URLS, PKG_SOURCE_URLS with PKG_BUILD_SYSTEM,\n"
            "  or an explicit PKG_METHOD (prebuilt / source_build / headers).")
    endif()
    if(NOT _method STREQUAL "find" AND NOT _urls)
        message(FATAL_ERROR
            "download_package(${name}): method '${_method}' has no download URLs\n"
            "  set PKG_PREBUILT_URLS or PKG_SOURCE_URLS for this package.")
    endif()
    set(PKG_DOWNLOAD_URLS "${_urls}")

    message(STATUS "download_package(${name}): method '${_method}'")
    message(STATUS "download_package(${name}): install prefix ${PKG_PREFIX}")
    file(MAKE_DIRECTORY "${PKG_PREFIX}" "${PKG_WORK_DIR}")
    include("${LOADER_METHOD_DIR}/${_method}.cmake")
    cmake_language(CALL pkg_${_method} "${name}")
    if(NOT EXISTS "${PKG_PREFIX}/.ready")
        _loader_cleanup_subst()
        message(FATAL_ERROR
            "download_package(${name}): install finished but ${PKG_PREFIX}/.ready was not created")
    endif()
    _loader_cleanup_subst()

    string(TIMESTAMP _download_end "%s")
    math(EXPR _download_elapsed "${_download_end} - ${_download_start}")
    message(STATUS "download_package(${name}): installed in ${_download_elapsed}s")
endfunction()

# ------------------------------------------------------------
# Loading a single package
# ------------------------------------------------------------

# Current state of a package:
#   cache    already downloaded (PKG_PREFIX/.ready exists)
#   download the configuration requests a download, or the recipe forces a build
#   system   use system libraries (PKG_METHOD=find or an external root variable)
#   missing  no usable source yet; a path must be requested
function(_loader_package_state name out)
    if(EXISTS "${PKG_PREFIX}/.ready")
        set(${out} "cache" PARENT_SCOPE)
        return()
    endif()

    _loader_config_get_package("${name}" _method _path)
    if(_method STREQUAL "download")
        set(${out} "download" PARENT_SCOPE)
        return()
    endif()

    if(PKG_METHOD STREQUAL "find")
        set(${out} "system" PARENT_SCOPE)
        return()
    endif()
    if(PKG_METHOD)
        # prebuilt / source_build / headers all download their archive.
        set(${out} "download" PARENT_SCOPE)
        return()
    endif()

    foreach(_var IN LISTS PKG_FIND_VARS)
        if(${_var} OR DEFINED ENV{${_var}})
            set(${out} "system" PARENT_SCOPE)
            return()
        endif()
    endforeach()

    set(${out} "missing" PARENT_SCOPE)
endfunction()

# Whether a package can be downloaded automatically: defaults to having URLs
# for the selected method (prebuilt or source) and can be overridden by the
# recipe with PKG_AUTO_DOWNLOAD.
function(_loader_can_download out)
    set(_can FALSE)
    if(PKG_AUTO_DOWNLOAD STREQUAL "")
        _loader_package_method(_method)
        _loader_method_urls("${_method}" _urls)
        if(_urls)
            set(_can TRUE)
        endif()
    elseif(PKG_AUTO_DOWNLOAD)
        set(_can TRUE)
    endif()
    set(${out} ${_can} PARENT_SCOPE)
endfunction()

# Format a byte count as B/KB/MB.
function(_loader_human_size bytes out)
    if(NOT bytes)
        set(${out} "0 B" PARENT_SCOPE)
    elseif(bytes GREATER_EQUAL 1048576)
        math(EXPR _mb "${bytes} / 1048576")
        set(${out} "${_mb} MB" PARENT_SCOPE)
    elseif(bytes GREATER_EQUAL 1024)
        math(EXPR _kb "${bytes} / 1024")
        set(${out} "${_kb} KB" PARENT_SCOPE)
    else()
        set(${out} "${bytes} B" PARENT_SCOPE)
    endif()
endfunction()

# Extract a version string from a header file. The regex must contain exactly one
# capture group around the version.
function(_loader_version_from_file file pattern out)
    set(${out} "" PARENT_SCOPE)
    if(NOT EXISTS "${file}")
        return()
    endif()
    file(READ "${file}" _text)
    if(_text MATCHES "${pattern}")
        set(${out} "${CMAKE_MATCH_1}" PARENT_SCOPE)
    endif()
endfunction()

# Whether a version falls outside [min, max]; bounds may be "NONE".
# Non-fatal counterpart of _loader_validate_version(), used before a package is
# declared.
function(_loader_version_out_of_range min_version max_version version out)
    set(${out} FALSE PARENT_SCOPE)
    if("${min_version}" STREQUAL "NONE" AND "${max_version}" STREQUAL "NONE")
        return()
    endif()
    if(NOT "${min_version}" STREQUAL "NONE" AND version VERSION_LESS min_version)
        set(${out} TRUE PARENT_SCOPE)
    elseif(NOT "${max_version}" STREQUAL "NONE" AND version VERSION_GREATER max_version)
        set(${out} TRUE PARENT_SCOPE)
    endif()
endfunction()

# Version of an install root without declaring the package. Recipes may provide
# pkg_<ident>_version(<root> <out>) (the package name with '-' replaced by '_');
# without it nothing is known and "" is returned, which keeps the old behaviour
# (accept the discovered path).
function(_loader_probe_version name root out)
    set(${out} "" PARENT_SCOPE)
    string(MAKE_C_IDENTIFIER "${name}" _ident)
    if(NOT COMMAND "pkg_${_ident}_version")
        return()
    endif()
    set(_version "")
    cmake_language(CALL "pkg_${_ident}_version" "${root}" _version)
    if(NOT "${_version}" STREQUAL "")
        set(${out} "${_version}" PARENT_SCOPE)
    endif()
endfunction()

# Optional recipe hook called after the archive is extracted and before it is
# configured/built: pkg_<ident>_prepare(<archive root>). Recipes use it to patch
# source files (for example compiler incompatibilities in released tarballs).
function(_loader_prepare_source name root)
    string(MAKE_C_IDENTIFIER "${name}" _ident)
    if(COMMAND "pkg_${_ident}_prepare")
        cmake_language(CALL "pkg_${_ident}_prepare" "${root}")
    endif()
endfunction()

# Optional recipe hook called after a package was downloaded and installed:
#   prebuilt / headers: pkg_<ident>_normalize(<extracted archive root>)
#   source_build:       pkg_<ident>_normalize(<install prefix>)
# It brings the package-specific layout to the canonical include/, lib/ and bin/
# layout that pkg_<ident>_declare() imports, and may prune files that are not
# part of the package's runtime/development surface.
function(_loader_normalize_package name prefix)
    string(MAKE_C_IDENTIFIER "${name}" _ident)
    if(COMMAND "pkg_${_ident}_normalize")
        cmake_language(CALL "pkg_${_ident}_normalize" "${prefix}")
    endif()
endfunction()

# Validate a resolved version against the requested [min, max] range.
# Bounds may be "NONE"; the check is skipped when both are NONE.
function(_loader_validate_version name version min_version max_version)
    if(min_version STREQUAL "NONE" AND max_version STREQUAL "NONE")
        return()
    endif()
    if(NOT version)
        message(FATAL_ERROR
            "load_package(${name}): cannot determine the version of the selected ${name}\n"
            "  use NONE for both bounds, or choose a versioned install.")
    endif()

    if(NOT min_version STREQUAL "NONE" AND version VERSION_LESS min_version)
        message(FATAL_ERROR
            "load_package(${name}): version ${version} is older than the minimum required ${min_version}")
    endif()
    if(NOT max_version STREQUAL "NONE" AND version VERSION_GREATER max_version)
        message(FATAL_ERROR
            "load_package(${name}): version ${version} is newer than the maximum allowed ${max_version}")
    endif()

    message(STATUS
        "load_package(${name}): version ${version} satisfies the requested range")
endfunction()

# Resolve the version of the loaded package and validate the requested range.
function(_loader_check_version name min_version max_version)
    set(_version "${PKG_RESOLVED_VERSION}")
    if(NOT _version AND EXISTS "${PKG_PREFIX}/.ready")
        set(_version "${PKG_VERSION}")
    endif()
    if(_version)
        set_property(GLOBAL PROPERTY "LOADER_PACKAGE_VERSION_${name}" "${_version}")
    endif()
    _loader_validate_version("${name}" "${_version}" "${min_version}" "${max_version}")
endfunction()

function(_loader_load_one name min_version max_version)
    # Load the package under the recipe directory's real spelling: otherwise one
    # package can be registered twice (as ICU and icu) and the second
    # declaration returns early without any targets.
    _loader_find_recipe("${name}" _recipe)
    if(_recipe)
        _loader_canonical_name("${name}" _canonical_name)
        if(_canonical_name AND NOT "${_canonical_name}" STREQUAL "${name}")
            set(name "${_canonical_name}")
        endif()
    endif()

    get_property(_loaded GLOBAL PROPERTY LOADER_LOADED_PACKAGES)
    if("${name}" IN_LIST _loaded)
        return()
    endif()

    if(NOT _recipe)
        string(TOUPPER "${name}" _upper)
        message(STATUS "load_package(${name}): no recipe, trying find_package(${_upper})")
        find_package(${_upper} QUIET)
        if(DEFINED ${_upper}_VERSION)
            set(PKG_RESOLVED_VERSION "${${_upper}_VERSION}")
        endif()
        _loader_check_version("${name}" "${min_version}" "${max_version}")
        _loader_register("${name}")
        return()
    endif()
    get_filename_component(_recipe_dir "${_recipe}" DIRECTORY)

    # Default locations and settings for the package; the recipe may override them.
    set(PKG_NAME "${name}")
    set(PKG_PREFIX   "${PACKAGE_CACHE_DIR}/${name}-${TOOLCHAIN_ID}")
    set(PKG_WORK_DIR "${PACKAGE_CACHE_DIR}/_work/${name}-${TOOLCHAIN_ID}")
    set(PKG_METHOD "")
    set(PKG_URLS "")
    set(PKG_SOURCE_URLS "")
    set(PKG_PREBUILT_URLS "")
    set(PKG_COPY "")
    set(PKG_TARGETS "")
    set(PKG_FIND_VARS "")
    set(PKG_DEPENDS "")
    set(PKG_BUILD_SYSTEM "")
    set(PKG_CMAKE_ARGS "")
    set(PKG_OPENSSL_TARGET "")
    set(PKG_EXTRACT_PREFIX "")
    set(PKG_SOURCE_SUBDIR "")
    set(PKG_DOWNLOAD_TIMEOUT 300)
    set(PKG_IMPORT_ONLY "")
    set(PKG_AUTO_DOWNLOAD "")
    set(PKG_SEARCH_ROOTS "")
    set(PKG_LOCATE_HEADER "")
    set(PKG_LOCATE_GLOBS "")
    set(PKG_VERSION "")
    set(PKG_RESOLVED_VERSION "")
    set(PKG_EXTRACT_PATHS "")
    set(PKG_CONFIGURE_COMMAND "")
    set(PKG_HEADERS "")
    set(PKG_MAKE_SHELL "")
    set(PKG_CMAKE_TEMPLATE "")

    include("${_recipe}")

    package_platform(_platform)
    if(EXISTS "${_recipe_dir}/${_platform}.cmake")
        include("${_recipe_dir}/${_platform}.cmake")
    endif()

    # Load prerequisites first: their imported targets must exist before this
    # package is declared, and a download/build may need them.
    _loader_load_prerequisites("${name}")

    # 1) Check whether it is already downloaded / available.
    _loader_package_state("${name}" _state)
    if(_state STREQUAL "local")
        message(STATUS "load_package(${name}): using local installation ${_path}")
    elseif(_state STREQUAL "system")
        message(STATUS "load_package(${name}): using system libraries")
    elseif(_state STREQUAL "download")
        message(STATUS "load_package(${name}): no cache, downloading and building")
    endif()

    # 2) Not downloaded: ask for a path (JSON table -> auto-discovery -> picker).
    if(_state STREQUAL "missing")
        ask_package_path("${name}" _found _path)

        # An auto-discovered install must satisfy the requested range. Do not
        # declare it and fail: ask for another directory instead (the picker is
        # only used when PACKAGE_PROMPT is on; CI keeps the hard error).
        if(_found AND PACKAGE_PROMPT)
            get_property(_found_by GLOBAL PROPERTY "LOADER_CFG_${name}_BY")
            if(_found_by STREQUAL "auto")
                _loader_probe_version("${name}" "${_path}" _probe_version)
                while(NOT "${_probe_version}" STREQUAL "")
                    _loader_version_out_of_range("${min_version}" "${max_version}"
                        "${_probe_version}" _out_of_range)
                    if(NOT _out_of_range)
                        break()
                    endif()

                    message(STATUS
                        "load_package(${name}): ${_path} provides version ${_probe_version}, "
                        "outside the requested range; asking for another directory")
                    _loader_show_picker("${name}" "${PKG_LOCATE_HEADER}" "${_path}" _picked)
                    if(NOT _picked)
                        set(_found 0)
                        break()
                    endif()

                    set(_path "${_picked}")
                    _loader_config_set_package("${name}" "local" "${_path}" "user")
                    _loader_config_save()
                    _loader_probe_version("${name}" "${_path}" _probe_version)
                endwhile()
            endif()
        endif()

        if(_found)
            set(_state "local")
        else()
            # The picker was canceled: download when possible, otherwise fail.
            _loader_can_download(_can)
            if(_can)
                message(STATUS "load_package(${name}): no path selected, downloading instead")
                _loader_config_set_package("${name}" "download" "" "fallback")
                _loader_config_save()
                set(_state "download")
            else()
                message(FATAL_ERROR
                    "load_package(${name}): ${name} was not found and has no download source.\n"
                    "  Install it and reconfigure, or add its path to ${PACKAGE_CONFIG_FILE}:\n"
                    "    \"packages\": { \"${name}\": { \"method\": \"local\", \"path\": \"D:/path/to/${name}\" } }\n"
                    "  You can also point -DPACKAGE_CONFIG_FILE=<file> at another configuration file.")
            endif()
        endif()
    endif()

    # 3) Import from a local directory, or download when needed.
    if(_state STREQUAL "local")
        set(PKG_PREFIX "${_path}")
        set(PKG_IMPORT_ONLY ON)
    elseif(_state STREQUAL "download")
        download_package("${name}")
    elseif(_state STREQUAL "cache")
        message(STATUS "load_package(${name}): using cache ${PKG_PREFIX}")
    endif()

    # 4) Create the imported targets and verify the requested version range.
    #    CMake command names cannot hold '-': package names are used as C
    #    identifiers there (portable-file-dialogs -> pkg_portable_file_dialogs_declare).
    string(MAKE_C_IDENTIFIER "${name}" _declare_ident)
    if(NOT COMMAND "pkg_${_declare_ident}_declare")
        message(FATAL_ERROR "load_package(${name}): missing pkg_${_declare_ident}_declare()")
    endif()
    # Snapshot the imported targets so that include demotion covers every
    # target the recipe imports, even for recipes that do not list PKG_TARGETS.
    if(CMAKE_VERSION VERSION_GREATER_EQUAL "3.21")
        get_directory_property(_imported_before IMPORTED_TARGETS)
    endif()
    cmake_language(CALL "pkg_${_declare_ident}_declare")

    # Local and cached installs (MSYS2, prebuilt caches) often expose the whole
    # toolchain include root on their imported targets. Its CRT headers would
    # shadow the headers of the active compiler, so demote them for every
    # package, not only for the ones whose recipe remembers to ask.
    set(_demote_targets ${PKG_TARGETS})
    if(DEFINED _imported_before)
        get_directory_property(_imported_after IMPORTED_TARGETS)
        list(REMOVE_ITEM _imported_after ${_imported_before})
        list(APPEND _demote_targets ${_imported_after})
    endif()
    if(_demote_targets)
        list(REMOVE_DUPLICATES _demote_targets)
        demote_runtime_includes(${_demote_targets})
    endif()

    _loader_check_version("${name}" "${min_version}" "${max_version}")
    _loader_register("${name}")
    if(PKG_TARGETS)
        message(STATUS "load_package(${name}): imported targets: ${PKG_TARGETS}")
    endif()
    get_property(_resolved_version GLOBAL PROPERTY "LOADER_PACKAGE_VERSION_${name}")
    if(_resolved_version)
        message(STATUS "load_package(${name}): ready (version ${_resolved_version})")
    else()
        message(STATUS "load_package(${name}): ready")
    endif()
endfunction()

# ------------------------------------------------------------
# Public API
# ------------------------------------------------------------

# Load a package with a version range:
#   load_package(<name> <min_version|NONE> <max_version|NONE>)
# Both bounds are inclusive; NONE disables that bound.
function(load_package name min_version max_version)
    if(NOT ARGC EQUAL 3)
        message(FATAL_ERROR
            "load_package(): usage: load_package(<name> <min_version|NONE> <max_version|NONE>)")
    endif()
    if("${name}" STREQUAL "")
        message(FATAL_ERROR "load_package(): package name must not be empty")
    endif()

    # Package names are case-insensitive: use the recipe directory's spelling so
    # "ICU" and "icu" are the same package.
    _loader_canonical_name("${name}" _canonical_name)
    if(_canonical_name)
        set(name "${_canonical_name}")
    endif()

    foreach(_bound IN ITEMS min_version max_version)
        if(NOT "${${_bound}}" STREQUAL "NONE"
           AND NOT "${${_bound}}" MATCHES "^[0-9]+(\\.[0-9]+)*$")
            message(FATAL_ERROR
                "load_package(${name}): invalid ${_bound} '${${_bound}}' "
                "(use NONE or a numeric version such as 1.2.3)")
        endif()
    endforeach()

    if(NOT min_version STREQUAL "NONE" AND NOT max_version STREQUAL "NONE"
       AND min_version VERSION_GREATER max_version)
        message(FATAL_ERROR
            "load_package(${name}): minimum version ${min_version} is greater than maximum version ${max_version}")
    endif()

    # Already loaded: validate the requested range against the stored version.
    get_property(_loaded GLOBAL PROPERTY LOADER_LOADED_PACKAGES)
    if("${name}" IN_LIST _loaded)
        get_property(_known_version GLOBAL PROPERTY "LOADER_PACKAGE_VERSION_${name}")
        _loader_validate_version("${name}" "${_known_version}" "${min_version}" "${max_version}")
        return()
    endif()

    _loader_load_one("${name}" "${min_version}" "${max_version}")

    # Write the latest settings back when a configuration file exists; do not
    # create one when nothing has been decided.
    if(EXISTS "${PACKAGE_CONFIG_FILE}")
        _loader_config_save()
    endif()

    # Update VS Code IntelliSense from the loaded packages (disable with
    # GENERATE_INTELLISENSE=OFF).
    _loader_generate_intellisense()
endfunction()

# Link the imported targets declared by each package to a target:
#   link_packages(<target> [PRIVATE|PUBLIC|INTERFACE] <name>...)
# Packages that have not been loaded yet are loaded first.
function(link_packages target)
    if(NOT TARGET "${target}")
        message(FATAL_ERROR "link_packages(${target}): target does not exist")
    endif()

    set(_args ${ARGN})
    set(_visibility PUBLIC)
    if(_args)
        list(GET _args 0 _first)
        if(_first STREQUAL "PRIVATE"
           OR _first STREQUAL "PUBLIC"
           OR _first STREQUAL "INTERFACE")
            set(_visibility "${_first}")
            list(REMOVE_AT _args 0)
        endif()
    endif()

    if(NOT _args)
        message(FATAL_ERROR "link_packages(${target}): at least one package name is required")
    endif()

    set(_targets "")
    foreach(_name IN LISTS _args)
        # Accept any spelling of a package name ("ICU" vs "icu").
        _loader_canonical_name("${_name}" _canonical_name)
        if(_canonical_name)
            set(_name "${_canonical_name}")
        endif()

        get_property(_loaded GLOBAL PROPERTY LOADER_LOADED_PACKAGES)
        if(NOT "${_name}" IN_LIST _loaded)
            load_package("${_name}" NONE NONE)
        endif()

        get_property(_pkg_targets GLOBAL PROPERTY "LOADER_TARGETS_${_name}")
        if(NOT _pkg_targets)
            message(FATAL_ERROR
                "link_packages(${target}): package '${_name}' does not declare PKG_TARGETS\n"
                "  link its targets directly with target_link_libraries()")
        endif()
        list(APPEND _targets ${_pkg_targets})
    endforeach()

    list(REMOVE_DUPLICATES _targets)
    target_link_libraries("${target}" ${_visibility} ${_targets})
endfunction()

# Copy the DLLs of loaded packages next to the target's output directory
# (so double-clicking the exe works on Windows as well).
function(copy_package_dlls target)
    if(NOT TARGET "${target}")
        message(FATAL_ERROR "copy_package_dlls(${target}): target does not exist")
    endif()

    get_target_property(_type "${target}" TYPE)
    if(_type STREQUAL "INTERFACE_LIBRARY")
        return()
    endif()

    get_property(_dlls GLOBAL PROPERTY PACKAGE_DLLS)
    get_property(_runtime_dirs GLOBAL PROPERTY PACKAGE_RUNTIME_DIRS)
    if(NOT _dlls AND NOT _runtime_dirs)
        return()
    endif()

    if(_dlls)
        add_custom_command(TARGET "${target}" POST_BUILD
            COMMAND "${CMAKE_COMMAND}" -E copy_if_different
                    ${_dlls}
                    "$<TARGET_FILE_DIR:${target}>"
            COMMENT "Copying package DLLs to $<TARGET_FILE_DIR:${target}>")
    endif()

    # Runtime configuration trees, for example fontconfig's etc/fonts.
    foreach(_entry IN LISTS _runtime_dirs)
        string(REPLACE "|" ";" _parts "${_entry}")
        list(GET _parts 0 _src)
        list(GET _parts 1 _dst)
        add_custom_command(TARGET "${target}" POST_BUILD
            COMMAND "${CMAKE_COMMAND}" -E copy_directory
                    "${_src}" "$<TARGET_FILE_DIR:${target}>/${_dst}"
            COMMENT "Copying package runtime files to $<TARGET_FILE_DIR:${target}>/${_dst}")
    endforeach()
endfunction()
