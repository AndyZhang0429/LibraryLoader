# LibraryLoader - a standalone CMake third-party library loader.
#
# Single entry point (include once, before creating targets):
#   include(".../LibraryLoader/cmake/LibraryLoader.cmake")
#
# Available commands:
#   load_package(<name> <min|NONE> <max|NONE>) load/download/build one package
#   link_packages(<target> openssl zlib ...)  link packages to a target by name
#   copy_package_binaries(<target>)           copy package bin/ and runtime trees next to the target
#   copy_package_dlls(<target>)               deprecated alias of copy_package_binaries
#   apply_warnings(<target>)                  common compiler warnings
#   install_layout(<target> [files...])       install layout
#   ask_package_path(<name> <ok> <path>)      ask for a package path (1/0; 0 = canceled)
#   package_dependencies(<name> <out>)        prerequisites of a package, in load order
#   download_package(<name>)                  download and install a package
#
# Resolution flow (inside load_package):
#   prerequisites (PKG_DEPENDS) -> already downloaded -> JSON table -> probe local
#   installs -> show picker -> if the picker returns 0: auto-download when
#   possible, otherwise fail.
#   After each package, .vscode/c_cpp_properties.json is updated.
#
# This file includes the submodules and enables the static runtime as configured.
# Package recipes live in cmake/packages/<name>/, install methods in cmake/methods/.

include_guard(GLOBAL)

# Load configuration first: the JSON file may set STATIC_RUNTIME / GITHUB_MIRROR etc.
include("${CMAKE_CURRENT_LIST_DIR}/PackageConfig.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/LoadPackage.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/StaticRuntime.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/CompilerWarnings.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/Packaging.cmake")

# MinGW: link libgcc/libstdc++ statically by default so the exe does not depend
# on compiler DLLs.
option(STATIC_RUNTIME "Statically link libgcc/libstdc++ on MinGW" ON)

if(STATIC_RUNTIME)
    static_runtime()
endif()
