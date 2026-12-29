cmake_minimum_required(VERSION 3.20)
project(loader-example VERSION 1.0.0 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

# Single entry point of the package loader (point this at your own copy).
include("${CMAKE_CURRENT_LIST_DIR}/cmake/LibraryLoader.cmake")

# Load every dependency. One call per package:
#   load_package(<name> <min_version|NONE> <max_version|NONE>)
# The range is inclusive; NONE disables a bound. Downloadable packages are
# fetched and built into 3rdparty/ on first configure, while vulkan uses the
# locally installed SDK (no download source; a picker appears when missing).
# Packages that declare PKG_DEPENDS (libssh2, curl) load their prerequisites
# first automatically.
load_package(vulkan NONE NONE)
load_package(openssl 3.0 NONE)
load_package(boost 1.80 NONE)
load_package(zlib 1.2.11 NONE)
load_package(nghttp2 1.50 NONE)
load_package(brotli NONE NONE)   # brotli has no configure-time version macro
load_package(zstd 1.5 2.0)

# Built on top of the core packages above.
load_package(fmt 12 NONE)
load_package(spdlog 1.17 NONE)
load_package(nlohmann_json 3.12 NONE)
load_package(lz4 1.11 NONE)
load_package(libuv 1.53 NONE)
load_package(cares 1.34 NONE)
load_package(pcre2 10.40 NONE)
load_package(libssh2 1.11 NONE)
load_package(curl 8 NONE)
load_package(icu 70 NONE)
load_package(gmp 6.2 NONE)

# Graphics stack used by the test program below.
load_package(glfw 3.4 NONE)
load_package(glm 1.0 NONE)

add_executable(loader_demo example/main.cpp)

# Link by package name instead of remembering imported target names.
link_packages(loader_demo PRIVATE
    openssl boost zlib nghttp2 brotli zstd
    fmt spdlog nlohmann_json lz4 libuv cares pcre2
    libssh2 curl icu gmp)
copy_package_binaries(loader_demo)
apply_warnings(loader_demo)
install_layout(loader_demo)

# Graphics smoke test: GLM math + GLFW window + Vulkan instance.
add_executable(test_graphics example/test/test_graphics.cpp)
link_packages(test_graphics PRIVATE glfw glm vulkan)
copy_package_binaries(test_graphics)
apply_warnings(test_graphics)
install_layout(test_graphics)
