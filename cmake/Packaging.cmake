# Install layout: executable, package runtime DLLs and optional extra files are
# installed into the same directory.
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

    foreach(_file IN LISTS ARGN)
        if(EXISTS "${_file}")
            install(FILES "${_file}" DESTINATION .)
        endif()
    endforeach()
endfunction()
