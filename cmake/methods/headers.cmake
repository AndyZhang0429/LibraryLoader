# Header-only install: download -> extract -> copy the headers, no build step.
#
# Recipe fields:
#   PKG_HEADERS  copy list relative to the archive root, "src" or "src=dst".
#                A plain "src" is installed under include/. A glob such as
#                "*.h=include/stb" expands against the archive root and copies
#                every match into the destination directory.

function(pkg_headers name)
    _loader_download(_archive)
    _loader_extract("${_archive}" _root)

    # Package-specific normalization of the extracted tree (optional hook).
    _loader_normalize_package("${name}" "${_root}")

    if(NOT PKG_HEADERS)
        message(FATAL_ERROR "pkg_headers(${name}): PKG_HEADERS is empty")
    endif()

    foreach(_entry IN LISTS PKG_HEADERS)
        if(_entry MATCHES "^([^=]+)=([^=]+)$")
            set(_src "${CMAKE_MATCH_1}")
            set(_dst "${CMAKE_MATCH_2}")
        else()
            set(_src "${_entry}")
            set(_dst "include/${_entry}")
        endif()

        if(_src MATCHES "\\*")
            file(GLOB _matches "${_root}/${_src}")
            if(NOT _matches)
                message(FATAL_ERROR
                    "pkg_headers(${name}): '${_src}' matched no files in ${_root}")
            endif()
            file(MAKE_DIRECTORY "${PKG_PREFIX}/${_dst}")
            foreach(_match IN LISTS _matches)
                file(COPY "${_match}" DESTINATION "${PKG_PREFIX}/${_dst}")
            endforeach()
            continue()
        endif()

        set(_src_path "${_root}/${_src}")
        if(NOT EXISTS "${_src_path}")
            message(FATAL_ERROR
                "pkg_headers(${name}): '${_src}' not found in ${_root}")
        endif()

        set(_dst_path "${PKG_PREFIX}/${_dst}")
        if(IS_DIRECTORY "${_src_path}")
            file(MAKE_DIRECTORY "${_dst_path}")
            file(COPY "${_src_path}/" DESTINATION "${_dst_path}")
        else()
            get_filename_component(_dst_dir "${_dst_path}" DIRECTORY)
            file(MAKE_DIRECTORY "${_dst_dir}")
            file(COPY "${_src_path}" DESTINATION "${_dst_dir}")
        endif()
    endforeach()

    file(TOUCH "${PKG_PREFIX}/.ready")
    message(STATUS "pkg_headers(${name}): header-only package ready at ${PKG_PREFIX}")
endfunction()
