# Prebuilt archive install: download -> extract -> keep only the needed
# directories -> register DLLs.
#
# Recipe fields:
#   PKG_PREBUILT_URLS   prebuilt archive URLs tried in order
#                       (the legacy PKG_URLS is accepted as a fallback)
#   PKG_COPY            copy map, defaults to "include;lib;bin", supports "src=dst"
#   PKG_EXTRACT_PREFIX  root directory inside the archive (optional; by default a
#                       single top-level directory is stripped automatically)
#   PKG_EXTRACT_PATHS   only extract these subtrees from the archive (optional;
#                       paths are relative to the archive's top-level directory)

function(pkg_prebuilt name)
    _loader_download(_archive)
    _loader_extract("${_archive}" _root)

    # Package-specific normalization of the extracted tree before the generic
    # copy map installs it (optional per-package hook).
    _loader_normalize_package("${name}" "${_root}")

    message(STATUS "pkg_prebuilt(${name}): installing prebuilt files")

    set(_map include lib bin)
    if(PKG_COPY)
        set(_map ${PKG_COPY})
    endif()

    foreach(_e IN LISTS _map)
        if(NOT _e)
            continue()
        endif()

        if(_e MATCHES "^([^=]+)=([^=]+)$")
            set(_src "${CMAKE_MATCH_1}")
            set(_dst "${CMAKE_MATCH_2}")
        else()
            set(_src "${_e}")
            set(_dst "${_e}")
        endif()

        set(_src_path "${_root}/${_src}")
        if(NOT EXISTS "${_src_path}")
            message(FATAL_ERROR
                "pkg_prebuilt(${name}): '${_src}' not found in the archive\n"
                "  extracted to: ${_root}\n"
                "  check PKG_EXTRACT_PREFIX / PKG_COPY")
        endif()

        set(_dst_path "${PKG_PREFIX}/${_dst}")
        get_filename_component(_dst_parent "${_dst_path}" DIRECTORY)
        file(MAKE_DIRECTORY "${_dst_parent}")

        # Moving a directory is much cheaper than copying thousands of files;
        # fall back to a copy when the destination already exists or the move
        # crosses volumes.
        set(_placed FALSE)
        if(NOT EXISTS "${_dst_path}")
            execute_process(
                COMMAND "${CMAKE_COMMAND}" -E rename "${_src_path}" "${_dst_path}"
                RESULT_VARIABLE _rename_rc
                OUTPUT_QUIET
                ERROR_QUIET)
            if(_rename_rc EQUAL 0)
                message(STATUS "pkg_prebuilt(${name}): moved ${_src} -> ${_dst}")
                set(_placed TRUE)
            endif()
        endif()
        if(NOT _placed)
            message(STATUS "pkg_prebuilt(${name}): copying ${_src} -> ${_dst}")
            file(COPY "${_src_path}/" DESTINATION "${_dst_path}")
        endif()
    endforeach()

    # Runtime DLLs are collected in the package's bin/ and copied next to the exe
    # by copy_package_dlls().
    register_package_dlls("${PKG_PREFIX}/bin/*.dll")

    file(REMOVE_RECURSE "${PKG_WORK_DIR}/extract")
    file(TOUCH "${PKG_PREFIX}/.ready")
    message(STATUS "pkg_prebuilt(${name}): package ready at ${PKG_PREFIX}")
endfunction()
