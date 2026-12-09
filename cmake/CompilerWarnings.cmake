# Common compiler warning flags, applied to a specific target.

include_guard(GLOBAL)

function(apply_warnings target)
    if(NOT TARGET "${target}")
        message(FATAL_ERROR "apply_warnings(${target}): target does not exist")
    endif()

    if(MSVC)
        target_compile_options("${target}" PRIVATE
            /W4
            /permissive-
            /utf-8
            /EHsc
        )
    else()
        target_compile_options("${target}" PRIVATE
            -Wall
            -Wextra
            -Wpedantic
        )
    endif()
endfunction()
