# Google Benchmark: microbenchmark support library
# (https://github.com/google/benchmark)

set(PKG_DOWNLOAD_TIMEOUT 900)
set(PKG_BUILD_SYSTEM cmake)
set(PKG_TARGETS benchmark::benchmark)
set(PKG_VERSION "1.9.1")
set(PKG_LOCATE_HEADER "include/benchmark/benchmark.h")
set(PKG_LOCATE_GLOBS "lib*/libbenchmark.*" "lib*/benchmark.lib")
set(PKG_CMAKE_ARGS
    -DBUILD_SHARED_LIBS=OFF
    -DBENCHMARK_ENABLE_TESTING=OFF
    -DBENCHMARK_ENABLE_GTEST_TESTS=OFF)
set(PKG_SOURCE_URLS
    "https://github.com/google/benchmark/archive/refs/tags/v1.9.1.tar.gz")

function(pkg_benchmark_declare)
    if(TARGET benchmark::benchmark)
        return()
    endif()

    find_path(_BENCHMARK_INCLUDE_DIR benchmark/benchmark.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_BENCHMARK_LIBRARY NAMES benchmark
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64)

    if(NOT _BENCHMARK_INCLUDE_DIR OR NOT _BENCHMARK_LIBRARY)
        message(FATAL_ERROR
            "pkg_benchmark_declare: benchmark not found under ${PKG_PREFIX}\n"
            "  include: ${_BENCHMARK_INCLUDE_DIR}\n"
            "  library: ${_BENCHMARK_LIBRARY}")
    endif()

    add_library(benchmark::benchmark UNKNOWN IMPORTED GLOBAL)
    set_target_properties(benchmark::benchmark PROPERTIES
        IMPORTED_LOCATION "${_BENCHMARK_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_BENCHMARK_INCLUDE_DIR}")

    register_package_dlls("${PKG_PREFIX}/bin/benchmark*.dll")
endfunction()
