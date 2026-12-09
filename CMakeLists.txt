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
load_package(vulkan NONE NONE)
load_package(openssl 3.0 NONE)
load_package(boost 1.80 NONE)
load_package(zlib 1.2.11 NONE)
load_package(nghttp2 1.50 NONE)
load_package(brotli NONE NONE)   # brotli has no configure-time version macro
load_package(zstd 1.5 2.0)

add_executable(loader_demo example/main.cpp)

# Link by package name instead of remembering imported target names.
link_packages(loader_demo openssl boost zlib nghttp2 brotli zstd)
copy_package_dlls(loader_demo)
apply_warnings(loader_demo)
install_layout(loader_demo)
