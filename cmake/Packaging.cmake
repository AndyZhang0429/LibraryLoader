# Install layout: executable, package DLLs, runtime directories and optional
# extra files are installed into the same directory.
#   cmake --install build --prefix <dir>

include_guard(GLOBAL)

function(install_layout target)
    if(NOT TARGET "${target}")
        message(FATAL_ERROR "install_layout(${target}): target does not exist")
    endif()

    install(TARGETS "${target}" RUNTIME DESTINATION .)

    get_property(_dlls GLOBAL PROPERTY PACKAGE_DLLS)
    if(_dlls)
        install(FILES ${_dlls} DESTINATION .)
    endif()

    # Runtime configuration trees registered by packages (for example
    # fontconfig's etc/fonts), installed at the same relative location.
    get_property(_runtime_dirs GLOBAL PROPERTY PACKAGE_RUNTIME_DIRS)
    foreach(_entry IN LISTS _runtime_dirs)
        string(REPLACE "|" ";" _parts "${_entry}")
        list(GET _parts 0 _src)
        list(GET _parts 1 _dst)
        if(EXISTS "${_src}")
            install(DIRECTORY "${_src}/" DESTINATION "${_dst}")
        endif()
    endforeach()

    foreach(_file IN LISTS ARGN)
        if(EXISTS "${_file}")
            install(FILES "${_file}" DESTINATION .)
        endif()
    endforeach()
endfunction()
