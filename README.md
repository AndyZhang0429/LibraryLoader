# LibraryLoader

A reusable CMake third-party library loader: **one `include`, then load and link packages by name**. Downloading, building and caching are handled by the library.

- Works on Linux / macOS / Windows (MinGW, MSVC, Cygwin)
- Detects the toolchain automatically (`mingw` / `msvc` / `native`) and isolates the cache per toolchain
- Probes libraries already installed on the machine (vcpkg / MSYS2 / `CMAKE_PREFIX_PATH` / package-specific directories)
- Shows a directory picker when nothing is found; if the picker is canceled, it downloads automatically when possible or fails with a clear error
- Stores choices and settings in `library-loader.json` and reuses them on the next configure
- Supports source builds (OpenSSL's `Configure`, plain CMake projects, Boost via `b2`) and prebuilt archives
- Package dependencies (`PKG_DEPENDS`) resolved by a directed graph; prerequisites are preprocessed and cached
- GitHub download mirror plus optional aria2c acceleration, falling back to the original URL
- Skips download/build when the `.ready` cache exists; delete the cache directory to reinstall
- MinGW links libgcc/libstdc++ statically by default; package DLLs can be deployed next to the executable

## Quick start

```cmake
cmake_minimum_required(VERSION 3.20)
project(demo LANGUAGES C CXX)

# Single entry point (point this at your own LibraryLoader/cmake copy;
# keep it after project())
include("${CMAKE_CURRENT_SOURCE_DIR}/vendor/LibraryLoader/cmake/LibraryLoader.cmake")

# Load dependencies: one call per package, inclusive version range,
# NONE disables a bound
load_package(openssl 3.0 NONE)
load_package(zlib 1.2.11 NONE)
load_package(brotli NONE NONE)   # no configure-time version to check
load_package(zstd 1.5 2.0)
load_package(nghttp2 1.50 NONE)
load_package(boost 1.80 NONE)

add_executable(demo main.cpp)

# Link by package name instead of remembering
# OpenSSL::SSL / ZLIB::ZLIB / brotli::dec / zstd::libzstd ...
link_packages(demo PRIVATE openssl zlib brotli zstd nghttp2 boost)

copy_package_binaries(demo)  # deploy each package's bin/ and runtime trees
apply_warnings(demo)      # common compiler warnings
install_layout(demo)      # install the executable and DLLs with cmake --install
```

## Demo project

This repository itself is a runnable demo (the root `CMakeLists.txt` loads each package with a version range and builds `example/main.cpp`):

```bash
cmake -S . -B build -G "MinGW Makefiles"
cmake --build build
./build/loader_demo.exe
```

The first configure downloads and builds seventeen packages (ICU and curl are the
slowest), which takes a while. `vulkan` uses the locally installed SDK: it has no
download source, so the SDK must be present (`VULKAN_SDK`) or selected in the
picker. `qt6`, `opencv` and `cuda` also have local-SDK recipes but are not part of
the demo build.

With a multi-config generator (for example Visual Studio), the executable is written to `build/<Config>/loader_demo.exe`.

## Resolution flow

For each `load_package(<name> <min> <max>)` call, the loader runs:

1. **Prerequisites**: load every package listed by `PKG_DEPENDS` (transitive, from the preprocessed graph)
2. **Already downloaded**: `<PACKAGE_CACHE_DIR>/<name>-<toolchain>/.ready` exists -> import it directly
3. **JSON table**: a `local` path is stored in `library-loader.json` -> use it
4. **Auto-discovery**: scan vcpkg, MSYS2, `CMAKE_PREFIX_PATH`, `CONDA_PREFIX` and recipe-specific directories; a discovered install outside the requested range is rejected and the picker asks for another directory. On Windows the MSYS2 environments (`mingw64`, `ucrt64`, `clang64`, `clangarm64`, `mingw32` under `C:/msys64`, `D:/msys64`, `E:/msys64` or `$MSYS2_ROOT`) are probed with the environment that owns the active compiler first (`$MSYSTEM` as fallback). A candidate root is accepted when it ships a CMake package config for the package under `lib/` or `share/` (`lib/cmake/<Name>/<Name>Config.cmake`, `<name>-config.cmake`, ...) — the files MSYS2 and CMake installs provide — or, for packages without one, when the recipe's `PKG_LOCATE_HEADER` / `PKG_LOCATE_GLOBS` match. Where layouts differ, recipes import the package's own CMake targets: `vulkan` uses the MSYS2 `VulkanHeaders` / `VulkanLoader` CMake packages (`Vulkan::Headers`, `Vulkan::Loader`) or the official SDK, and `freetype` accepts both `include/freetype` and `include/freetype2`.
5. **Directory picker**: still not found -> show a folder picker
6. **Picker canceled (returns 0)**:
   - the selected method has URLs (`PKG_PREBUILT_URLS` or `PKG_SOURCE_URLS`, or `PKG_AUTO_DOWNLOAD ON`) -> download
   - there is no download source (Vulkan, Qt, ...) -> fail and show how to set the path in JSON
7. **Version check**: the selected install must satisfy the requested `[min, max]` range
8. **Include hygiene**: every imported target of the package (and every target
   created by a `find_package()` inside its declare function) goes through
   `demote_runtime_includes()`. When a target's include directory contains C
   runtime headers (for example MSYS2's `mingw64/include`, which ships
   `pthread.h` and `wchar.h` next to the package headers), that directory is
   removed from `INTERFACE_INCLUDE_DIRECTORIES` and added as `-idirafter`:
   the active MinGW compiler's own headers win, while the package headers stay
   reachable. This also runs for local and cached (`.ready`) imports, and the
   demoted directories are still written to IntelliSense.
9. **IntelliSense**: write the include directories of all loaded packages to `.vscode/c_cpp_properties.json`

> The picker is currently implemented with Windows PowerShell. Other platforms skip the dialog and treat it as a cancellation.
> The dialog is owned by an invisible topmost helper window, so it opens in front of the editor; that helper also provides the taskbar button, so the picker can be found and brought back from the taskbar.

## Version constraints

`load_package(<name> <min_version|NONE> <max_version|NONE>)` takes exactly three arguments. Both bounds are inclusive, and `NONE` disables that bound.

- Versions are compared as dotted numeric versions (`VERSION_LESS` / `VERSION_GREATER`)
- For cached or downloaded packages the recipe version (`PKG_VERSION`) is used, unless the imported headers report a different version
- For local installs the version is read from the installed headers where possible (OpenSSL, Boost, zlib, nghttp2, zstd, Vulkan); local brotli installs cannot be version-checked, so bounds cause an error
- When the selected install is out of range, configuration fails; adjust the range or select another install
- A recipe may provide `pkg_<name>_version(<root> <out>)`; auto-discovered installs are then checked
  before they are declared, and an out-of-range one reopens the picker instead of failing the
  configure (`PACKAGE_PROMPT=OFF` keeps the hard error for CI)
- `NONE NONE` disables verification

## Package dependencies

A recipe declares the packages it needs with `PKG_DEPENDS`:

```cmake
set(PKG_DEPENDS "openssl;zlib")   # loaded before this package is declared
```

The loader reads every recipe it can see, builds a directed graph, rejects cycles
and preprocesses the transitive prerequisites of every package into a topological
order. Loading a package loads its prerequisites first, each with
`load_package(<name> NONE NONE)` (dependency edges carry no version range), and
only then resolves, downloads and declares the package itself. The imported
targets of a prerequisite are therefore available to `pkg_<name>_declare()` and to
a source build.

The graph is cached in `<build>/_loader/dependency-graph.cmake` and reused by later
configure runs; the cache key covers the SHA1 of every recipe file, the recipe
directories, the package platform and the cache format version, so editing,
adding or removing a recipe rebuilds it once. Recipes are executed once when the
graph is rebuilt (their top-level code only), so keep recipes declarative.

A cycle fails configuration with the offending path, for example
`dependency cycle detected: a -> b -> a`. A dependency without a recipe fails with
the known package list.

`package_dependencies(<name> <out_var>)` returns the preprocessed prerequisites of
a package (transitive, in load order, excluding the package itself).

## Build progress

Every stage prints a status line, including archive names, sizes and durations:

```text
-- load_package(zlib): downloading https://github.com/madler/zlib/releases/download/v1.3.1/zlib-1.3.1.tar.gz
-- load_package(zlib): downloaded 1 MB
-- load_package(zlib): extracting zlib-1.3.1.tar.gz
-- load_package(zlib): extracted to G:/proj/build/_pkg/zlib-mingw/extract/zlib-1.3.1 (1s)
-- pkg_source_build(zlib): configuring with CMake
--   source: G:/proj/build/_pkg/zlib-mingw/extract/zlib-1.3.1
--   build : G:/proj/build/_pkg/zlib-mingw/build
--   generator: MinGW Makefiles
-- pkg_source_build(zlib): configured in 3s
-- pkg_source_build(zlib): compiling (this may take a while)
-- pkg_source_build(zlib): compiled in 12s
-- pkg_source_build(zlib): installing to G:/proj/3rdparty/zlib-mingw
-- pkg_source_build(zlib): installed in 1s
-- pkg_source_build(zlib): package ready at G:/proj/3rdparty/zlib-mingw
-- download_package(zlib): installed in 17s
-- load_package(zlib): version 1.3.1 satisfies the requested range
-- load_package(zlib): imported targets: ZLIB::ZLIB
-- load_package(zlib): ready (version 1.3.1)
```

Prebuilt packages additionally report the copied directories (`pkg_prebuilt(...): moving include -> include` or `copying ...`).
Run CMake with `--log-level=VERBOSE` (CMake 3.15+) to also see extraction directories and registered DLL paths.

Large source archives can set `PKG_EXTRACT_PATHS` to unpack only the required subtrees.

Boost is compiled from source with `b2` (`PKG_BUILD_SYSTEM boost`): the build bootstraps `b2`,
compiles the selected static libraries, and imports the generated Boost CMake package so that
`Boost::<component>` targets (including dependencies) work. Bootstrap and b2 progress are printed
directly to the configure console. The first build takes several minutes; installing Boost locally
(MSYS2 `mingw-w64-x86_64-boost`, vcpkg, or a `BOOST_ROOT`) skips it.

## Configuration file: library-loader.json

Generated automatically after the first choice (project root by default; override with `-DPACKAGE_CONFIG_FILE=<file>`):

```json
{
  "schemaVersion": 1,
  "settings": {
    "toolchainId": "mingw",
    "packageCacheDir": "G:/proj/3rdparty",
    "githubMirror": "https://fastgit.cc/",
    "downloadProgress": true,
    "staticRuntime": true,
    "promptWhenMissing": true
  },
  "packages": {
    "openssl": { "method": "local", "path": "C:/Program Files/OpenSSL-Win64", "foundBy": "auto" },
    "zlib": { "method": "download" },
    "qt": { "method": "local", "path": "C:/Qt/6.8.0/msvc2022_64", "foundBy": "user" }
  }
}
```

- `method`: `local` (use a local install) or `download` (fetch and build)
- `foundBy`: `auto` (discovery), `user` (picker), `fallback` (downloaded after cancel), `config` (hand-written)
- A setting from the file is applied only when the corresponding CMake variable is not already defined; `-D` overrides are not written back
- To be asked again for a package, delete its entry under `packages`

## VS Code IntelliSense

`load_package()` generates or updates `.vscode/c_cpp_properties.json` automatically; no extra call is required. Every package named in the `load_package(...)` calls (including local SDKs such as Vulkan) ends up in `includePath`:

- `${workspaceFolder}/**` and `3rdparty/**/include` (project sources and cached packages)
- Include directories of imported targets (including local installations)
- Directories moved out of targets by `demote_runtime_includes()` (for example MSYS2's `mingw64/include`)
- Compiler path, C/C++ standards and `intelliSenseMode` from the current CMake toolchain

The output defaults to `<project root>/.vscode/c_cpp_properties.json`; change it with
`-DINTELLISENSE_CONFIG_FILE=<file>` and disable generation with `-DGENERATE_INTELLISENSE=OFF`.
An existing configuration that was not generated automatically is never overwritten. The file contains absolute local paths and is ignored by `.gitignore` by default.

## Directory structure

```
LibraryLoader/
├─ CMakeLists.txt              # demo project: loads packages, builds the example
├─ library-loader.json         # generated package paths and settings (one per project)
├─ .vscode/c_cpp_properties.json  # generated by load_package()
├─ cmake/
│  ├─ LibraryLoader.cmake      # single entry point: submodules, toolchain, static runtime
│  ├─ PackageConfig.cmake      # JSON config, auto-discovery, ask_package_path()
│  ├─ DependencyGraph.cmake    # PKG_DEPENDS graph, preprocessed prerequisites (cached)
│  ├─ LoadPackage.cmake        # load_package / link_packages / copy_package_binaries
│  ├─ Intellisense.cmake       # automatic IntelliSense generation (internal)
│  ├─ StaticRuntime.cmake      # static_runtime()
│  ├─ CompilerWarnings.cmake   # apply_warnings()
│  ├─ Packaging.cmake          # install_layout()
│  ├─ dialog/select_path.ps1   # directory picker window
│  ├─ methods/                 # prebuilt / source_build install methods
│  └─ packages/<name>/         # package recipes and platform overrides
└─ example/
   └─ main.cpp                 # demo program
```

## API

### `load_package(<name> <min_version|NONE> <max_version|NONE>)`

Loads one package. The call requires exactly three arguments; both bounds are inclusive and `NONE` disables a bound.
It loads the prerequisites declared by the recipe first (see [Package dependencies](#package-dependencies)), then checks the cache, then the JSON table, then auto-discovery, then the picker; after a canceled picker it downloads or fails. The selected install is then validated against the version range.

```cmake
load_package(openssl 3.0 NONE)
load_package(zlib 1.2.11 1.3)
load_package(vulkan NONE NONE)      # no version check
```

### `package_dependencies(<name> <out_var>)`

Sets `out_var` to the preprocessed prerequisites of `name`: transitive, in load order, excluding `name` itself. The dependency graph is built and cached on first use.

```cmake
package_dependencies(curl _deps)    # e.g. openssl;zlib;zstd
```

### `ask_package_path(<name> <out_ok> <out_path>)`

Resolves a package path: first the `library-loader.json` table, then auto-discovery, then a picker.
`out_ok` is `1` on success (`out_path` is the package root) and `0` when canceled or not found.

```cmake
ask_package_path(zlib _ok _path)
if(NOT _ok)
    message(FATAL_ERROR "Install zlib or specify its path manually")
endif()
```

### `download_package(<name>)`

Downloads, builds and installs a package (prebuilt archive or source build). Returns immediately when the `.ready` cache exists. `load_package()` calls it when the picker returns 0 and the package has a download source. Prerequisites declared by the recipe are loaded first.

### `link_packages(<target> [PRIVATE|PUBLIC|INTERFACE] <name>...)`

Links the imported targets declared by each package to `target`; defaults to `PUBLIC`. Packages that have not been loaded yet are loaded first.

```cmake
add_executable(app main.cpp)
link_packages(app PRIVATE openssl zlib)
```

### `copy_package_binaries(<target>)`

Deploys the complete `bin/` directory of every loaded package to the target's
output directory (POST_BUILD), together with the explicit runtime directories
registered by packages (for example fontconfig's `etc/fonts`). The loader
registers a package's `bin/` directory as a deployment task when the package is
loaded; downloaded packages are normalized first, so their `bin/` contains the
complete runtime set, including transitive DLLs such as FFmpeg's
`swresample-*.dll` or librsvg's `textstyle.dll`. A no-op when no package has a
`bin/` directory or runtime tree.

For local installs, the registered `bin/` is the package prefix's `bin/`
directory. If that prefix is a shared environment (for example an MSYS2
`mingw64/` root), the whole environment `bin/` is deployed; use a
package-specific prefix when a smaller output is required.

`copy_package_dlls(<target>)` is the deprecated compatibility name: it forwards
to `copy_package_binaries()` and emits a CMake deprecation message.

### `apply_warnings(<target>)`

`/W4 /permissive- /utf-8 /EHsc` with MSVC, `-Wall -Wextra -Wpedantic` otherwise.

### `static_runtime()`

Links libgcc/libstdc++ statically on MinGW. Called automatically by the entry point when `STATIC_RUNTIME=ON`.

### `install_layout(<target> [extra files...])`

Installs the target, package DLLs, runtime support directories and optional
extra files into the install root.

## Variables

| Variable | Default | Description |
| --- | --- | --- |
| `TOOLCHAIN_ID` | auto-detected | `mingw` / `msvc` / `native`, used in cache directory names; override with `-DTOOLCHAIN_ID=` |
| `PACKAGE_CACHE_DIR` | `<project root>/3rdparty`, or `%LOCALAPPDATA%/LibraryLoader/packages` on Windows removable/network drives | Package cache root; several projects can share one cache |
| `PACKAGE_DIRS` | empty | Additional recipe directories (semicolon-separated), searched before `cmake/packages` |
| `PACKAGE_CONFIG_FILE` | `<project root>/library-loader.json` | Package paths and settings |
| `PACKAGE_PROMPT` | `ON` | Show the directory picker when a dependency is missing (set `OFF` for CI) |
| `PACKAGE_PICKER` | `cmake/dialog/select_path.ps1` | Picker script, replaceable with a custom UI |
| `GENERATE_INTELLISENSE` | `ON` | Generate `.vscode/c_cpp_properties.json` after loading |
| `INTELLISENSE_CONFIG_FILE` | `<project root>/.vscode/c_cpp_properties.json` | Auto-generated IntelliSense configuration path |
| `GITHUB_MIRROR` | `https://fastgit.cc/` | Prefix mirror for GitHub URLs; empty disables it |
| `DOWNLOAD_PROGRESS` | `ON` | Show download progress |
| `STATIC_RUNTIME` | `ON` | Link libgcc/libstdc++ statically on MinGW |
| `OPENSSL_SOURCE_VERSION` | `3.5.0` | OpenSSL version used when building from source |
| `BOOST_LIBS` | `system;filesystem;program_options;regex;thread;chrono;date_time;atomic;serialization` | Boost libraries compiled by `b2` (semicolon-separated, or `all`); the runtime link matches `STATIC_RUNTIME` |
| `ARIA2C` | auto-detected | aria2c executable used to accelerate downloads |
| `PERL` / `MAKE_PROGRAM` | auto-detected | Used when building OpenSSL and ICU from source |

> `PACKAGE_CACHE_DIR`, `PACKAGE_DIRS`, `TOOLCHAIN_ID` and `PACKAGE_PROMPT` are best set before
> `include(LibraryLoader.cmake)`; they can also be written to the `settings` block of `library-loader.json`.

## Package recipes

Built-in recipes (downloaded and built from source unless noted):

- core: `openssl`, `boost`, `zlib`, `nghttp2`, `brotli`, `zstd`
- general purpose: `fmt`, `spdlog`, `nlohmann_json`, `simdjson`, `lz4`, `libuv`, `cares`, `pcre2`, `icu`, `yaml-cpp`, `mbedtls`, `libsodium`
- math: `gmp`, `mpfr`, `mpc`, `imath`
- compression and archives: `xz`, `libarchive`
- graphics and fonts: `glfw`, `sdl2`, `glm`, `imgui`, `imguizmo` (depends on `imgui`), `freetype`, `harfbuzz`, `librsvg`
- media: `ffmpeg` (`libavformat`, `libavcodec`, `libavutil`, `libswscale`)
- 3D asset loading: `cgltf`, `ufbx`, `assimp`
- physics and animation: `jolt`, `bullet3`, `ozz-animation`
- image codecs: `libpng`, `libjpeg-turbo`, `libjpeg` (IJG reference implementation), `libwebp`, `libtiff`, `openexr` (depends on `imath`), `basisu`
- audio: `openal`, `miniaudio`, `libsndfile`, `opus`, `ogg`, `vorbis` (depends on `ogg`), `flac`
- scripting, data and concurrency: `lua`, `sol2`, `entt`, `tbb`, `flatbuffers`, `cereal`
- testing: `googletest`, `benchmark`
- dialogs, processes, dynamic loading: `portable-file-dialogs`, `nativefiledialog-extended`, `reproc`, `dylib`
- header-only: `stb`, `cgltf`, `miniaudio`, `sol2`, `entt`, `cereal`, `portable-file-dialogs`, `cli11`, `doctest`, `tomlplusplus`, `catch2` (installed by the `headers` method)
- with dependencies: `libssh2` (`openssl`), `curl` (`openssl`, `zlib`, `zstd`, `brotli`, `nghttp2`), `mpfr` (`gmp`), `mpc` (`mpfr`), `libpng` (`zlib`), `vorbis` (`ogg`), `openexr` (`imath`)
- local only, no download source: `vulkan`, `qt6`, `opencv`, `cuda`, `opencl`, `sqlite3`, `bzip2`, `protobuf` (plus local installs of `librsvg` on non-Windows)

Package names are case-insensitive everywhere: `load_package(ICU 78 NONE)`,
`link_packages(app PRIVATE icu)`, `set(PKG_DEPENDS "GMP")`, `package_dependencies(DEPCASE ...)`
and the keys of `library-loader.json` all refer to the same package and resolve to
the recipe directory's spelling.

### FFmpeg and librsvg

The media/SVG pair used by the engine is loaded with the same API:

```cmake
load_package(ffmpeg NONE NONE)      # ffmpeg::avformat, ::avcodec, ::avutil, ::swscale
load_package(librsvg 2.50 NONE)     # librsvg::librsvg
link_packages(engineg PRIVATE ffmpeg librsvg)
copy_package_binaries(engineg)
```

`ffmpeg` imports only `libavformat`, `libavcodec`, `libavutil` and `libswscale`.
On Windows the recipe downloads the LGPL shared build from FFmpeg-Builds, which
ships the headers, the import libraries and the DLLs. On other platforms it
builds FFmpeg from the official tarball with `--disable-everything` and enables
only the H.264/HEVC/VP8/VP9/AV1 decoders, the MOV/Matroska/AVI demuxers,
swscale and the file protocol. Audio decoders, `libavfilter` and
`libswresample` are disabled in that build and are not imported on Windows
either. No audio support is linked.

On Windows, `librsvg` prefers the prebuilt GTK3 development bundle published by
gvsbuild, which carries the headers, import libraries and DLLs of the complete
SVG stack. The bundle is much larger than the SVG stack (it also contains GTK,
GStreamer, C++ wrappers and PDB files); the recipe's
`pkg_librsvg_normalize()` hook keeps the headers and import libraries of the SVG
stack, drops PDBs/tools, and keeps every runtime DLL from the bundle so
transitive imports such as `textstyle.dll` are present. The default gvsbuild
release is `2025.2.0` (librsvg 2.59.2);
set `-DLIBRSVG_GVSBUILD_VERSION=<release>` to use another gvsbuild release.
On other platforms, or when no prebuilt is available, install librsvg with the
local package manager (MSYS2, vcpkg, Homebrew or the distribution) in a prefix
that also contains its dependencies.

Its imported target `librsvg::librsvg` carries the include and link requirements
of `glib`/`gobject` (and `gio`), `cairo`, `gdk-pixbuf`, `pango`, `fontconfig`,
`harfbuzz` and `freetype`; no separate `glib`, `cairo` or `gdk-pixbuf` packages
are needed. The package's complete `bin/` directory is deployed by
`copy_package_binaries()`, including its indirect runtime imports. Only an install built with
Pango/Fontconfig support can render SVG text; SVG rendering is static (no
animation).

For local Windows installs, keep the MSYS2 environment of the librsvg package
and the active compiler the same (for example the MSYS2 UCRT64 toolchain for a
UCRT64 librsvg); mixing UCRT and MSVCRT runtimes can fail at runtime. The gvsbuild
prebuilt uses the Microsoft UCRT and C ABI; it links with MinGW, but the VC++
runtime (`vcruntime140.dll` and `vcruntime140_1.dll`) must be available at run
time (Windows 10 and newer provide the UCRT itself).

On Windows, both the prebuilt and MSYS2 installations ship fontconfig's
configuration as `etc/fonts`. `copy_package_binaries()` deploys `bin/` and `etc/fonts`
next to the executable, which is where fontconfig looks when its DLL is deployed
flat; a minimal `fonts.conf` that lists `WINDOWSFONTDIR` and
`WINDOWSUSERFONTDIR` is generated when the prefix has no packaged
configuration. This lets fontconfig find the Windows system fonts without
requiring `FONTCONFIG_PATH` to point into MSYS2.

`libssh2`, `curl`, `mpfr` and `mpc` are the reference for `PKG_DEPENDS`: loading
them loads and declares their prerequisites first, and their build steps receive
the install prefix of every prerequisite (for example `OPENSSL_ROOT_DIR` or
`--with-gmp-include=`).

`vulkan`, `qt6`, `opencv` and `cuda` are installed by their vendors. When one is
missing the picker asks for the SDK root and the choice is stored in
`library-loader.json`; canceling the picker fails with instructions instead of
downloading. `qt6` imports `QT6_COMPONENTS` (`Core;Gui;Widgets` by default),
`opencv` imports `OPENCV_COMPONENTS` (`core;imgproc;imgcodecs`) and `cuda`
imports `CUDA_COMPONENTS` (`cudart`). Qt runtime plugins are not under the
package's `bin/`; deploy them with `windeployqt`.

`icu`, `gmp`, `mpfr`, `mpc`, `xz` and `libsodium` build with their own configure
script and makefiles (`PKG_BUILD_SYSTEM make` plus `PKG_CONFIGURE_COMMAND`); on
Windows that needs an MSYS2/MinGW environment with `bash` and GNU `make` on `PATH`
(or `-DMAKE_PROGRAM=...`). The POSIX shell is discovered by `_loader_find_bash()`:
`PATH`, Git for Windows (registry and the usual install directories), MSYS2/MSYS
(`MSYS2_ROOT`, environment directories, drive roots), with WSL reported but not
used because it cannot drive the MSYS makefiles. Autotools scripts — ICU's in
particular — split paths at spaces, so every path handed to configure/make is
space-free: a shell, compiler or cache path containing spaces is mapped through
its 8.3 short name or, when that is unavailable, a `subst` virtual drive created
for the build and removed afterwards; the inherited `PATH` only keeps entries
without spaces. ICU adds `PKG_MAKE_SHELL` so make also runs inside
bash with the shell's own `/usr/bin` tools on `PATH`; its source tarball extracts
to `icu/source`, which is the `PKG_SOURCE_SUBDIR` the recipe uses. On Windows the
static ICU target carries `U_STATIC_IMPLEMENTATION` for consumers.

OpenAL Soft installs its own CMake package (`OpenAL::OpenAL`); the `openal` recipe
uses it when present, so a static build carries `AL_LIBTYPE_STATIC` and the
Windows system libraries its backends need (winmm, avrt, ...) on the target.
Older installations without the CMake package are imported by hand and get the
same `AL_LIBTYPE_STATIC` (static MinGW library) plus winmm/ole32/avrt.

Header-only packages use `PKG_METHOD headers` with a `PKG_HEADERS` copy list: the
archive is downloaded and extracted, then the listed files/directories (with
`src=dst` and glob support) are copied into the package cache. `stb`, `cli11` and
`doctest` are built this way, and `stb`'s implementation is enabled with
`STB_IMAGE_IMPLEMENTATION` as usual.

Library packages without a build system of their own (Dear ImGui) use a
recipe-provided CMakeLists template (`PKG_CMAKE_TEMPLATE`): the method writes it
into the extracted source tree and builds/installs the library into the package
cache like any other source build. `imgui` is precompiled that way: its headers
land in `include/`, `libimgui.a` in `lib/`, and the backend headers/sources in
`imgui/backends` for the application to compile the backend it uses. The release
tag is used by default; `-DIMGUI_DOCKING=ON` switches to the docking branch and
`-DIMGUI_SOURCE_VERSION=<tag>` selects another release. `imguizmo`, `lua` and
`basisu` (Basis Universal transcoder) use the same mechanism, and `imguizmo`
declares `PKG_DEPENDS imgui`, so loading it loads and precompiles imgui first.

Each package lives in `cmake/packages/<name>/package.cmake` and may declare:

| Field | Description |
| --- | --- |
| `PKG_PREBUILT_URLS` | Prebuilt archive URLs tried in order (original URLs only; mirrors are added by the library); preferred when set |
| `PKG_SOURCE_URLS` | Source archive URLs tried in order; used by `source_build` and `headers` |
| `PKG_URLS` | Legacy single URL list; still accepted and treated as source URLs when a build system is set, otherwise as prebuilt URLs |
| `PKG_BUILD_SYSTEM` | `cmake`, `make`, `openssl` or `boost`; enables a source build |
| `PKG_CONFIGURE_COMMAND` | Configure command for `PKG_BUILD_SYSTEM make` (a CMake list; run from the source directory, so it can use `${PKG_PREFIX}`) |
| `PKG_MAKE_SHELL` | Bash used to run `make` / `make install` for makefiles that need POSIX tools (ICU); its `/usr/bin` and the compiler directory are added to `PATH` |
| `PKG_CMAKE_ARGS` | Extra arguments passed to CMake |
| `PKG_SOURCE_SUBDIR` | Subdirectory containing CMakeLists.txt (for example `build/cmake` for zstd) |
| `PKG_COPY` | Copy map for prebuilt archives, default `include;lib;bin`, supports `src=dst` |
| `PKG_EXTRACT_PREFIX` | Root directory inside the archive; by default a single top-level directory is stripped |
| `PKG_EXTRACT_PATHS` | Only extract these subtrees from the archive (paths relative to the top-level directory); useful for very large source archives |
| `PKG_FIND_VARS` | When one of these variables (or the same environment variable) is set, use the system library via `find` |
| `PKG_SEARCH_ROOTS` | Extra roots scanned by auto-discovery (for example install locations under Program Files) |
| `PKG_LOCATE_HEADER` | Characteristic header (relative path) used to validate a candidate root, or a `;` list of alternatives (for example `include/freetype/freetype.h;include/freetype2/freetype/freetype.h`); without it the package is not auto-discovered |
| `PKG_LOCATE_GLOBS` | Library file globs used to validate a candidate root; at least one must match |
| `PKG_AUTO_DOWNLOAD` | Overrides the default "can download" decision (which is based on the URLs of the selected method) |
| `PKG_VERSION` | Version provided by the recipe (used for cached/downloaded packages) |
| `PKG_TARGETS` | Imported targets provided by the package, used by `link_packages()` |
| `PKG_DEPENDS` | Packages loaded before this one (semicolon-separated names, no version range); resolved by the dependency graph |
| `PKG_DOWNLOAD_TIMEOUT` | Download timeout in seconds, default 300 |
| `PKG_METHOD` | Explicit install method (usually unnecessary; inferred from the recipe); `headers` installs a header-only archive without building |
| `PKG_HEADERS` | Copy list for `PKG_METHOD headers`: `src` or `src=dst` relative to the archive root; plain paths are installed under `include/`, globs are expanded |
| `PKG_CMAKE_TEMPLATE` | CMakeLists.txt template written into the extracted source for projects without their own build system (for example `imgui`) |

A recipe can register runtime support directories with
`register_package_runtime_dir(<source_dir> <destination>)`;
`copy_package_binaries()` and `install_layout()` copy them next to the
executable. `librsvg` uses this for fontconfig's `etc/fonts` on Windows.

A recipe may also provide `pkg_<name>_normalize(<root>)`. It is called after the
download/extraction step (for `prebuilt` and `headers` with the extracted archive
root) or after `source_build` with the install prefix, before the package is
marked ready. It may move, prune or rename files so that the result follows the
canonical `include/`, `lib/` and `bin/` layout imported by
`pkg_<name>_declare()`; this keeps the declaration independent of whether the
package came from a prebuilt archive or a source build. `librsvg` uses it to prune
the gvsbuild GTK3 bundle down to the SVG stack.

A recipe should also set `PKG_VERSION` to the version it provides. Its
`pkg_<name>_declare()` may set `PKG_RESOLVED_VERSION` in `PARENT_SCOPE` to the version
actually imported (for example read from a local header); `load_package()` uses that
value for range checks and falls back to `PKG_VERSION` for cached/downloaded packages.
In command names `-` is replaced by `_` (CMake identifiers):
`portable-file-dialogs` implements `pkg_portable_file_dialogs_declare()` and
`pkg_portable_file_dialogs_version()`.

A recipe may also provide `pkg_<name>_version(<root> <out>)`: it reports the version
of an install root without declaring it, so `load_package()` can reject an
auto-discovered install outside the requested range and show the picker before any
imported target is created.

A recipe may also provide `pkg_<name>_prepare(<archive root>)`: it is called after
the archive is extracted and before it is configured/built, to patch source files
of a released tarball (for example ICU 79.1 has C++14 digit separators inside
`#if` expressions that GCC 16 rejects; the ICU recipe replaces them there).

> When assembling a version from several header macros, never test a component with
> `if(<component>)`: `0` is a false constant in CMake, so `1.17.0` would look like an
> unknown version. Compare against `""` instead.

A recipe must implement:

```cmake
function(pkg_<name>_declare)
    if(TARGET Foo::Foo)
        return()
    endif()
    # Import from ${PKG_PREFIX}, or call find_package(...)
    add_library(Foo::Foo INTERFACE IMPORTED GLOBAL)
endfunction()
```

Optional platform override: `cmake/packages/<name>/<platform>.cmake`, with platform being one of
`windows-mingw`, `windows-msvc`, `windows-msys`, `darwin`, `linux`.

Recipes without download URLs and without a build system (such as the Vulkan SDK or Qt) cannot be downloaded: when the package is missing and the user cancels the picker, configuration fails with a message showing how to set the path.

### Download method selection

When `load_package()` decides to download:

1. An explicit `PKG_METHOD` from the recipe -> use it
2. `PKG_PREBUILT_URLS` set -> `prebuilt`
3. `PKG_BUILD_SYSTEM` set -> `source_build`
4. A legacy `PKG_URLS` without a build system -> `prebuilt`
5. Otherwise -> fail and suggest a local path

`PKG_SOURCE_URLS` without `PKG_BUILD_SYSTEM` is not downloadable unless
`PKG_METHOD headers` is set explicitly.

## Cache

The cache directory is `<PACKAGE_CACHE_DIR>/<name>-<toolchain>`. A `.ready` marker is written after installation. Delete the directory to download again or switch versions.

On Windows the default cache is `<project root>/3rdparty` on fixed drives and `%LOCALAPPDATA%/LibraryLoader/packages` on removable or network drives: those drives are extremely slow for many small files (Boost alone has ~17k headers), so extraction and builds run on the local disk. Override the location with `-DPACKAGE_CACHE_DIR=...`.

Download/build work directories live under `<PACKAGE_CACHE_DIR>/_work/<name>-<toolchain>` (also on the fast disk). Archives left by older versions in `<build>/_pkg` are migrated automatically.

A successfully downloaded archive is kept in `<PACKAGE_CACHE_DIR>/_work/<name>-<toolchain>/archive` with an `.ok` marker and reused when the package is reinstalled or an earlier extraction was interrupted. Delete the work directory to force a fresh download.

> When a `.ready` cache exists, the recipe imports from it even if `OPENSSL_ROOT_DIR` or another root variable is set.
> Delete the cache directory first to switch to a system library.

## Migrating from the old `mt_` API

| Old | New |
| --- | --- |
| Four includes such as `include(LoadPackage)` | `include(LibraryLoader.cmake)` once |
| `mt_load_package(openssl)` | `load_package(openssl NONE NONE)` |
| `load_package(a b c ...)` (several names) | one `load_package(<name> <min> <max>)` call per package |
| `mt_copy_package_dlls(t)` | `copy_package_binaries(t)` |
| `mt_apply_warnings(t)` | `apply_warnings(t)` |
| `mt_static_runtime()` | `static_runtime()` (called automatically by default) |
| `mt_install_layout()` | `install_layout(t)` |
| `MT_TOOLCHAIN_ID` / `MT_DOWNLOAD_PROGRESS` / `MT_GITHUB_MIRROR` | `TOOLCHAIN_ID` / `DOWNLOAD_PROGRESS` / `GITHUB_MIRROR` |
| `MT_OPENSSL_VERSION` | `OPENSSL_SOURCE_VERSION` |
| `MT_ARIA2C` / `MT_PERL` / `MT_MAKE_PROGRAM` | `ARIA2C` / `PERL` / `MAKE_PROGRAM` |
| Hand-written imported target names in `target_link_libraries` | `link_packages(<target> openssl zlib ...)` |

## Requirements

- CMake 3.20 or newer
- Compilers: MinGW-w64, MSVC, GCC/Clang (Linux/macOS)
- Perl and make when building OpenSSL from source (`mingw32-make` on MinGW)
- bash and GNU make (for example MSYS2) when building ICU from source
- The directory picker uses the bundled Windows PowerShell / WinForms; other platforms skip it
- Optional: [aria2c](https://aria2.github.io/) for faster downloads

> For CI or unattended builds pass `-DPACKAGE_PROMPT=OFF`: missing packages are downloaded when possible, and packages without a download source fail.
