# Link libgcc/libstdc++ statically so the bin directory does not depend on
# MinGW runtime DLLs. Normally invoked by LibraryLoader.cmake when
# STATIC_RUNTIME=ON (the default).

include_guard(GLOBAL)

function(static_runtime)
    if(NOT MINGW)
        return()
    endif()

    execute_process(
        COMMAND "${CMAKE_CXX_COMPILER}" -print-file-name=libstdc++.a
        OUTPUT_VARIABLE _libstdcxx
        OUTPUT_STRIP_TRAILING_WHITESPACE
        ERROR_QUIET)

    # When the library is not found, -print-file-name returns the name unchanged.
    if(NOT _libstdcxx OR _libstdcxx STREQUAL "libstdc++.a"
       OR NOT EXISTS "${_libstdcxx}")
        message(WARNING "static_runtime: no static libstdc++ available (${CMAKE_CXX_COMPILER})")
        return()
    endif()

    add_link_options(-static-libgcc -static-libstdc++)
    message(STATUS "static_runtime: linking libgcc/libstdc++ statically")
endfunction()
