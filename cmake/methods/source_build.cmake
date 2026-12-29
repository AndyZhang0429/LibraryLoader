# Source install: download -> extract -> build -> install into PKG_PREFIX.
#
# Recipe fields:
#   PKG_BUILD_SYSTEM   cmake | make | openssl | boost
#   PKG_CMAKE_TEMPLATE CMakeLists.txt template copied into the source tree for
#                      projects without their own build system (optional)
#   PKG_CMAKE_ARGS     extra arguments passed to CMake
#   PKG_CONFIGURE_COMMAND  configure command for make builds (CMake list,
#                      executed in the source directory; may use ${PKG_PREFIX})
#   PKG_MAKE_SHELL     bash used to run make for projects whose makefiles need
#                      POSIX tools (ICU); its /usr/bin is added to PATH
#   PKG_SOURCE_SUBDIR  subdirectory containing CMakeLists.txt/Makefile (optional,
#                      e.g. build/cmake for zstd, source for ICU)
#   PKG_OPENSSL_TARGET set by packages/<name>/<platform>.cmake
#   PKG_EXTRACT_PREFIX root directory inside the archive (optional)
#   BOOST_LIBS         Boost libraries passed to b2 (boost builds only)

function(pkg_source_build name)
    _loader_download(_archive)
    _loader_extract("${_archive}" _root)
    _loader_prepare_source("${name}" "${_root}")

    if(PKG_BUILD_SYSTEM STREQUAL "cmake")
        set(_build "${PKG_WORK_DIR}/build")
        file(MAKE_DIRECTORY "${_build}")

        set(_src "${_root}")
        if(PKG_SOURCE_SUBDIR)
            set(_src "${_root}/${PKG_SOURCE_SUBDIR}")
            if(NOT IS_DIRECTORY "${_src}")
                # A layout change between versions is the usual cause; show the
                # alternatives instead of letting CMake fail on a missing path.
                file(GLOB_RECURSE _cmake_files "${_root}/CMakeLists.txt")
                message(FATAL_ERROR
                    "pkg_source_build(${name}): PKG_SOURCE_SUBDIR '${PKG_SOURCE_SUBDIR}' not found\n"
                    "  extracted to: ${_root}\n"
                    "  CMakeLists.txt found at:\n    ${_cmake_files}")
            endif()
        endif()

        # Projects without their own build system (for example Dear ImGui) get a
        # recipe-provided CMakeLists.txt written into the extracted source.
        if(PKG_CMAKE_TEMPLATE)
            if(NOT EXISTS "${PKG_CMAKE_TEMPLATE}")
                message(FATAL_ERROR
                    "pkg_source_build(${name}): PKG_CMAKE_TEMPLATE not found: ${PKG_CMAKE_TEMPLATE}")
            endif()
            file(READ "${PKG_CMAKE_TEMPLATE}" _cmake_template)
            file(WRITE "${_src}/CMakeLists.txt" "${_cmake_template}")
            message(STATUS "pkg_source_build(${name}): generated CMakeLists.txt from ${PKG_CMAKE_TEMPLATE}")
        endif()

        message(STATUS "pkg_source_build(${name}): configuring with CMake")
        message(STATUS "  source: ${_src}")
        message(STATUS "  build : ${_build}")
        if(CMAKE_GENERATOR)
            message(STATUS "  generator: ${CMAKE_GENERATOR}")
        endif()

        set(_generator_args)
        if(CMAKE_GENERATOR)
            list(APPEND _generator_args -G "${CMAKE_GENERATOR}")
        endif()
        if(CMAKE_MAKE_PROGRAM)
            list(APPEND _generator_args "-DCMAKE_MAKE_PROGRAM=${CMAKE_MAKE_PROGRAM}")
        endif()

        string(TIMESTAMP _phase_start "%s")
        execute_process(
            COMMAND "${CMAKE_COMMAND}"
                    -S "${_src}" -B "${_build}"
                    ${_generator_args}
                    "-DCMAKE_INSTALL_PREFIX=${PKG_PREFIX}"
                    "-DCMAKE_BUILD_TYPE=Release"
                    "-DCMAKE_C_COMPILER=${CMAKE_C_COMPILER}"
                    "-DCMAKE_CXX_COMPILER=${CMAKE_CXX_COMPILER}"
                    ${PKG_CMAKE_ARGS}
            RESULT_VARIABLE _rc
            OUTPUT_VARIABLE _out
            ERROR_VARIABLE _err)
        if(NOT _rc EQUAL 0)
            message(FATAL_ERROR "pkg_source_build(${name}): configure failed\n${_out}\n${_err}")
        endif()
        string(TIMESTAMP _phase_end "%s")
        math(EXPR _phase_elapsed "${_phase_end} - ${_phase_start}")
        message(STATUS "pkg_source_build(${name}): configured in ${_phase_elapsed}s")

        message(STATUS "pkg_source_build(${name}): compiling (this may take a while)")
        string(TIMESTAMP _phase_start "%s")
        execute_process(
            COMMAND "${CMAKE_COMMAND}" --build "${_build}" --config Release
            RESULT_VARIABLE _rc
            OUTPUT_VARIABLE _out
            ERROR_VARIABLE _err)
        if(NOT _rc EQUAL 0)
            message(FATAL_ERROR "pkg_source_build(${name}): build failed\n${_out}\n${_err}")
        endif()
        string(TIMESTAMP _phase_end "%s")
        math(EXPR _phase_elapsed "${_phase_end} - ${_phase_start}")
        message(STATUS "pkg_source_build(${name}): compiled in ${_phase_elapsed}s")

        message(STATUS "pkg_source_build(${name}): installing to ${PKG_PREFIX}")
        string(TIMESTAMP _phase_start "%s")
        execute_process(
            COMMAND "${CMAKE_COMMAND}" --build "${_build}" --target install --config Release
            RESULT_VARIABLE _rc
            OUTPUT_VARIABLE _out
            ERROR_VARIABLE _err)
        if(NOT _rc EQUAL 0)
            message(FATAL_ERROR "pkg_source_build(${name}): install failed\n${_out}\n${_err}")
        endif()
        string(TIMESTAMP _phase_end "%s")
        math(EXPR _phase_elapsed "${_phase_end} - ${_phase_start}")
        message(STATUS "pkg_source_build(${name}): installed in ${_phase_elapsed}s")

    elseif(PKG_BUILD_SYSTEM STREQUAL "openssl")
        if(PERL)
            set(_perl "${PERL}")
        else()
            find_program(_perl NAMES perl)
        endif()
        if(NOT _perl)
            message(FATAL_ERROR
                "pkg_source_build(${name}): perl not found\n"
                "  install Strawberry Perl or MSYS2 (D:/msys64), or use "
                "  -DPERL=<path> / -DOPENSSL_ROOT_DIR=<dir> with an existing OpenSSL")
        endif()

        if(MAKE_PROGRAM)
            set(_make "${MAKE_PROGRAM}")
        elseif(MSVC)
            find_program(_make NAMES nmake)
        else()
            find_program(_make NAMES mingw32-make make gmake)
        endif()
        if(NOT _make)
            message(FATAL_ERROR
                "pkg_source_build(${name}): make not found\n"
                "  install MSYS2 (D:/msys64) or pass -DMAKE_PROGRAM=<path>")
        endif()

        message(STATUS "pkg_source_build(${name}): configuring OpenSSL (target ${PKG_OPENSSL_TARGET})")
        string(TIMESTAMP _phase_start "%s")
        execute_process(
            COMMAND "${CMAKE_COMMAND}" -E env
                    "CC=${CMAKE_C_COMPILER}"
                    "CXX=${CMAKE_CXX_COMPILER}"
                    "${_perl}" Configure "${PKG_OPENSSL_TARGET}"
                    no-shared no-tests no-apps
                    "--prefix=${PKG_PREFIX}"
                    "--openssldir=${PKG_PREFIX}/ssl"
            WORKING_DIRECTORY "${_root}"
            RESULT_VARIABLE _rc
            OUTPUT_VARIABLE _out
            ERROR_VARIABLE _err)
        if(NOT _rc EQUAL 0)
            message(FATAL_ERROR "pkg_source_build(${name}): Configure failed\n${_out}\n${_err}")
        endif()
        string(TIMESTAMP _phase_end "%s")
        math(EXPR _phase_elapsed "${_phase_end} - ${_phase_start}")
        message(STATUS "pkg_source_build(${name}): configured in ${_phase_elapsed}s")

        # OpenSSL's Makefile uses $^X as PERL; MSYS perl writes /usr/bin/perl,
        # which native mingw32-make cannot resolve, so replace it with the native
        # path of _perl.
        if(WIN32 AND "${_perl}" MATCHES "^[A-Za-z]:[/\\\\]")
            set(_mk "${_root}/Makefile")
            if(EXISTS "${_mk}")
                file(READ "${_mk}" _mk_text)
                string(REPLACE "\r\n" "\n" _mk_text "${_mk_text}")
                string(REGEX REPLACE "\nPERL=[^\n]*" "\nPERL=${_perl}" _mk_text "${_mk_text}")
                file(WRITE "${_mk}" "${_mk_text}")
                message(STATUS "  patched Makefile PERL -> ${_perl}")
            endif()
        endif()

        # builddata.pm generated by MSYS perl does not end with "1;", which makes
        # a later "perl -Mconfigdata" fail with "did not return a true value".
        set(_bd "${_root}/builddata.pm")
        if(EXISTS "${_bd}")
            file(READ "${_bd}" _bd_text)
            if(NOT _bd_text MATCHES "1;[ \t\r\n]*$")
                file(APPEND "${_bd}" "\n1;\n")
                message(STATUS "  patched builddata.pm (added true value)")
            endif()
        endif()

        message(STATUS "pkg_source_build(${name}): compiling (this may take a while)")
        set(_make_args "")
        if(NOT MSVC)
            set(_make_args -j)
        endif()
        string(TIMESTAMP _phase_start "%s")
        execute_process(
            COMMAND "${_make}" ${_make_args}
            WORKING_DIRECTORY "${_root}"
            RESULT_VARIABLE _rc
            OUTPUT_VARIABLE _out
            ERROR_VARIABLE _err)
        if(NOT _rc EQUAL 0)
            message(FATAL_ERROR "pkg_source_build(${name}): build failed\n${_out}\n${_err}")
        endif()
        string(TIMESTAMP _phase_end "%s")
        math(EXPR _phase_elapsed "${_phase_end} - ${_phase_start}")
        message(STATUS "pkg_source_build(${name}): compiled in ${_phase_elapsed}s")

        message(STATUS "pkg_source_build(${name}): installing to ${PKG_PREFIX}")
        string(TIMESTAMP _phase_start "%s")
        execute_process(
            COMMAND "${_make}" install_sw
            WORKING_DIRECTORY "${_root}"
            RESULT_VARIABLE _rc
            OUTPUT_VARIABLE _out
            ERROR_VARIABLE _err)
        if(NOT _rc EQUAL 0)
            message(FATAL_ERROR "pkg_source_build(${name}): install failed\n${_out}\n${_err}")
        endif()
        string(TIMESTAMP _phase_end "%s")
        math(EXPR _phase_elapsed "${_phase_end} - ${_phase_start}")
        message(STATUS "pkg_source_build(${name}): installed in ${_phase_elapsed}s")

    elseif(PKG_BUILD_SYSTEM STREQUAL "boost")
        if(MSVC)
            set(_toolset msvc)
        elseif(CMAKE_CXX_COMPILER_ID MATCHES "Clang")
            set(_toolset clang)
        else()
            set(_toolset gcc)
        endif()

        set(_b2 "${_root}/b2")
        if(WIN32)
            set(_b2 "${_root}/b2.exe")
        endif()

        if(NOT EXISTS "${_b2}")
            message(STATUS "pkg_source_build(${name}): bootstrapping b2 (${_toolset}, this may take a while)")
            if(WIN32)
                if(_toolset STREQUAL "msvc")
                    set(_bootstrap_cmd cmd /c bootstrap.bat)
                else()
                    set(_bootstrap_cmd cmd /c bootstrap.bat ${_toolset})
                endif()
                execute_process(
                    COMMAND ${_bootstrap_cmd}
                    WORKING_DIRECTORY "${_root}"
                    RESULT_VARIABLE _rc)
            else()
                find_program(_bootstrap_shell NAMES bash sh)
                if(NOT _bootstrap_shell)
                    message(FATAL_ERROR
                        "pkg_source_build(${name}): bash/sh not found for bootstrap.sh")
                endif()
                execute_process(
                    COMMAND "${_bootstrap_shell}" "${_root}/bootstrap.sh" "--with-toolset=${_toolset}"
                    WORKING_DIRECTORY "${_root}"
                    RESULT_VARIABLE _rc)
            endif()
            if(NOT _rc EQUAL 0 OR NOT EXISTS "${_b2}")
                message(FATAL_ERROR "pkg_source_build(${name}): b2 bootstrap failed (see output above)")
            endif()
        endif()

        set(_with_args "")
        if(BOOST_LIBS STREQUAL "all")
            message(STATUS "pkg_source_build(${name}): compiling all Boost libraries with b2 (this may take a long time)")
        else()
            foreach(_lib IN LISTS BOOST_LIBS)
                list(APPEND _with_args "--with-${_lib}")
            endforeach()
            message(STATUS "pkg_source_build(${name}): compiling Boost with b2: ${BOOST_LIBS}")
        endif()

        set(_jobs 4)
        if(DEFINED ENV{NUMBER_OF_PROCESSORS})
            set(_jobs "$ENV{NUMBER_OF_PROCESSORS}")
        endif()
        if(CMAKE_BUILD_PARALLEL_LEVEL)
            set(_jobs "${CMAKE_BUILD_PARALLEL_LEVEL}")
        endif()

        set(_bits 64)
        if(CMAKE_SIZEOF_VOID_P EQUAL 4)
            set(_bits 32)
        endif()

        set(_runtime_link static)
        if(DEFINED STATIC_RUNTIME AND NOT STATIC_RUNTIME)
            set(_runtime_link shared)
        endif()

        string(TIMESTAMP _phase_start "%s")
        message(STATUS "pkg_source_build(${name}): running b2 (build progress follows)")
        execute_process(
            COMMAND "${_b2}"
                    -j${_jobs}
                    --ignore-site-config
                    --layout=system
                    "--stagedir=${_root}/stage"
                    variant=release
                    link=static
                    runtime-link=${_runtime_link}
                    threading=multi
                    "address-model=${_bits}"
                    "--toolset=${_toolset}"
                    ${_with_args}
                    stage
            WORKING_DIRECTORY "${_root}"
            RESULT_VARIABLE _rc)
        if(NOT _rc EQUAL 0)
            message(FATAL_ERROR "pkg_source_build(${name}): b2 build failed (see output above)")
        endif()
        string(TIMESTAMP _phase_end "%s")
        math(EXPR _phase_elapsed "${_phase_end} - ${_phase_start}")
        message(STATUS "pkg_source_build(${name}): compiled in ${_phase_elapsed}s")

        message(STATUS "pkg_source_build(${name}): installing Boost into ${PKG_PREFIX}")
        string(TIMESTAMP _phase_start "%s")
        file(REMOVE_RECURSE "${PKG_PREFIX}")
        file(MAKE_DIRECTORY "${PKG_PREFIX}/include" "${PKG_PREFIX}/lib")

        if(NOT EXISTS "${_root}/boost")
            message(FATAL_ERROR "pkg_source_build(${name}): Boost headers not found in ${_root}")
        endif()
        file(COPY "${_root}/boost/" DESTINATION "${PKG_PREFIX}/include/boost")

        file(GLOB _built_libs
            "${_root}/stage/lib/*.a"
            "${_root}/stage/lib/*.lib")
        if(NOT _built_libs)
            message(FATAL_ERROR "pkg_source_build(${name}): b2 produced no libraries in ${_root}/stage/lib")
        endif()
        foreach(_lib IN LISTS _built_libs)
            file(COPY "${_lib}" DESTINATION "${PKG_PREFIX}/lib")
        endforeach()

        # The generated CMake package assumes the stage layout, where the headers
        # are one level above the prefix. Patch the relative include path for the
        # install layout (lib/cmake -> ../../include).
        if(EXISTS "${_root}/stage/lib/cmake")
            file(MAKE_DIRECTORY "${PKG_PREFIX}/lib/cmake")
            file(COPY "${_root}/stage/lib/cmake/" DESTINATION "${PKG_PREFIX}/lib/cmake")
            file(GLOB_RECURSE _boost_cmake_files "${PKG_PREFIX}/lib/cmake/*.cmake")
            foreach(_cfg IN LISTS _boost_cmake_files)
                file(READ "${_cfg}" _cfg_text)
                string(REPLACE
                    [=["${_BOOST_CMAKEDIR}/../../../"]=]
                    [=["${_BOOST_CMAKEDIR}/../../include/"]=]
                    _cfg_text "${_cfg_text}")
                file(WRITE "${_cfg}" "${_cfg_text}")
            endforeach()
        endif()

        string(TIMESTAMP _phase_end "%s")
        math(EXPR _phase_elapsed "${_phase_end} - ${_phase_start}")
        message(STATUS "pkg_source_build(${name}): installed in ${_phase_elapsed}s")

    elseif(PKG_BUILD_SYSTEM STREQUAL "make")
        # Makefile-based projects (ICU): the recipe provides the configure
        # command (PKG_CONFIGURE_COMMAND), then make and make install run in the
        # source directory.
        set(_src "${_root}")
        if(PKG_SOURCE_SUBDIR)
            set(_src "${_root}/${PKG_SOURCE_SUBDIR}")
        endif()

        if(NOT IS_DIRECTORY "${_src}")
            file(GLOB _configure_scripts "${_root}/runConfigureICU")
            message(FATAL_ERROR
                "pkg_source_build(${name}): source directory not found: ${_src}\n"
                "  extracted to: ${_root}\n"
                "  PKG_SOURCE_SUBDIR: '${PKG_SOURCE_SUBDIR}'\n"
                "  runConfigureICU found at:\n    ${_configure_scripts}")
        endif()

        # configure/make scripts (ICU's especially) split paths at spaces: run
        # through a space-free alias of the source directory when needed.
        _loader_space_free_path("${_src}" _build_src _build_src_kind)
        if(NOT _build_src MATCHES " ")
            set(_src "${_build_src}")
        endif()

        if(PKG_CONFIGURE_COMMAND)
            message(STATUS "pkg_source_build(${name}): configuring (recipe configure command)")
            string(TIMESTAMP _phase_start "%s")
            execute_process(
                COMMAND ${PKG_CONFIGURE_COMMAND}
                WORKING_DIRECTORY "${_src}"
                RESULT_VARIABLE _rc
                OUTPUT_VARIABLE _out
                ERROR_VARIABLE _err)
            if(NOT _rc EQUAL 0)
                _loader_cleanup_subst()
                message(FATAL_ERROR
                    "pkg_source_build(${name}): configure failed\n${_out}\n${_err}\n"
                    "  command: ${PKG_CONFIGURE_COMMAND}")
            endif()
            string(TIMESTAMP _phase_end "%s")
            math(EXPR _phase_elapsed "${_phase_end} - ${_phase_start}")
            message(STATUS "pkg_source_build(${name}): configured in ${_phase_elapsed}s")
        elseif(NOT EXISTS "${_src}/Makefile" AND NOT EXISTS "${_src}/makefile")
            _loader_cleanup_subst()
            message(FATAL_ERROR
                "pkg_source_build(${name}): no PKG_CONFIGURE_COMMAND and no Makefile in ${_src}\n"
                "  the recipe needs a POSIX shell to configure: install Git for Windows or MSYS2\n"
                "  (WSL bash cannot run the MSYS makefiles)")
        endif()

        if(MAKE_PROGRAM)
            set(_make "${MAKE_PROGRAM}")
        else()
            find_program(_make NAMES make gmake mingw32-make)
        endif()
        if(NOT _make)
            _loader_cleanup_subst()
            message(FATAL_ERROR
                "pkg_source_build(${name}): make not found\n"
                "  install MSYS2 (make) or pass -DMAKE_PROGRAM=<path>")
        endif()

        set(_jobs 4)
        if(DEFINED ENV{NUMBER_OF_PROCESSORS})
            set(_jobs "$ENV{NUMBER_OF_PROCESSORS}")
        endif()
        if(CMAKE_BUILD_PARALLEL_LEVEL)
            set(_jobs "${CMAKE_BUILD_PARALLEL_LEVEL}")
        endif()

        # POSIX-style projects (ICU) need a real shell for their makefiles: sh,
        # sed and mkdir live in the shell's /usr/bin, and the compiler tools in
        # the compiler directory. Run make through that shell when a recipe
        # provides one.
        set(_make_build "${_make}" "-j${_jobs}")
        set(_make_install "${_make}" "install")
        if(PKG_MAKE_SHELL)
            if(NOT EXISTS "${PKG_MAKE_SHELL}")
                _loader_cleanup_subst()
                message(FATAL_ERROR
                    "pkg_source_build(${name}): PKG_MAKE_SHELL not found: ${PKG_MAKE_SHELL}")
            endif()

            get_filename_component(_make_dir "${_make}" DIRECTORY)
            get_filename_component(_make_name "${_make}" NAME)
            _loader_posix_path("${_make_dir}" _make_dir_posix)

            set(_shell_dirs "${_make_dir_posix}")
            _loader_space_free_path("${_make}" _make_safe _make_kind)
            _loader_posix_path("${_make_safe}" _make_posix)
            foreach(_compiler IN ITEMS "${CMAKE_C_COMPILER}" "${CMAKE_CXX_COMPILER}")
                if(_compiler)
                    _loader_space_free_path("${_compiler}" _compiler_safe _compiler_kind)
                    get_filename_component(_compiler_dir "${_compiler_safe}" DIRECTORY)
                    _loader_posix_path("${_compiler_dir}" _compiler_dir_posix)
                    list(APPEND _shell_dirs "${_compiler_dir_posix}")
                endif()
            endforeach()
            list(REMOVE_DUPLICATES _shell_dirs)
            string(REPLACE ";" ":" _shell_path "${_shell_dirs}")
            _loader_sanitized_path_env(_inherited_path)
            set(_shell_path "${_shell_path}:/usr/local/bin:/usr/bin:/bin")
            if(_inherited_path)
                set(_shell_path "${_shell_path}:${_inherited_path}")
            endif()

            set(_make_build
                "${PKG_MAKE_SHELL}" -c
                "export PATH='${_shell_path}' && exec '${_make_posix}' -j${_jobs}")
            set(_make_install
                "${PKG_MAKE_SHELL}" -c
                "export PATH='${_shell_path}' && exec '${_make_posix}' install")
        endif()

        message(STATUS "pkg_source_build(${name}): compiling with ${_make} -j${_jobs} (this may take a while)")
        string(TIMESTAMP _phase_start "%s")
        execute_process(
            COMMAND ${_make_build}
            WORKING_DIRECTORY "${_src}"
            RESULT_VARIABLE _rc
            OUTPUT_VARIABLE _out
            ERROR_VARIABLE _err)
        if(NOT _rc EQUAL 0)
            _loader_cleanup_subst()
            message(FATAL_ERROR "pkg_source_build(${name}): make failed\n${_out}\n${_err}")
        endif()
        string(TIMESTAMP _phase_end "%s")
        math(EXPR _phase_elapsed "${_phase_end} - ${_phase_start}")
        message(STATUS "pkg_source_build(${name}): compiled in ${_phase_elapsed}s")

        message(STATUS "pkg_source_build(${name}): installing to ${PKG_PREFIX}")
        string(TIMESTAMP _phase_start "%s")
        execute_process(
            COMMAND ${_make_install}
            WORKING_DIRECTORY "${_src}"
            RESULT_VARIABLE _rc
            OUTPUT_VARIABLE _out
            ERROR_VARIABLE _err)
        if(NOT _rc EQUAL 0)
            _loader_cleanup_subst()
            message(FATAL_ERROR "pkg_source_build(${name}): make install failed\n${_out}\n${_err}")
        endif()
        string(TIMESTAMP _phase_end "%s")
        math(EXPR _phase_elapsed "${_phase_end} - ${_phase_start}")
        message(STATUS "pkg_source_build(${name}): installed in ${_phase_elapsed}s")

    else()
        message(FATAL_ERROR
            "pkg_source_build(${name}): unknown PKG_BUILD_SYSTEM '${PKG_BUILD_SYSTEM}'")
    endif()

    # Package-specific layout normalization (optional per-package hook).
    _loader_normalize_package("${name}" "${PKG_PREFIX}")

    register_package_dlls("${PKG_PREFIX}/bin/*.dll")
    file(TOUCH "${PKG_PREFIX}/.ready")
    message(STATUS "pkg_source_build(${name}): package ready at ${PKG_PREFIX}")
endfunction()
