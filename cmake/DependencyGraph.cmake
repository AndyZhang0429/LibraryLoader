# Package dependency graph (directed graph).
#
# A recipe declares its prerequisites with a list of package names:
#
#   set(PKG_DEPENDS "openssl;zlib")
#
# The loader reads every recipe it can see, builds the directed graph, rejects
# cycles, resolves the transitive prerequisites of every package in topological
# order and caches that result. Loading a package is then a plain list lookup,
# and later configure runs include the cache instead of walking the graph again.
#
# Cache file: <CMAKE_BINARY_DIR>/_loader/dependency-graph.cmake
# Cache key:  SHA1 of every recipe file + package platform + recipe directories
#             + cache format version, so editing, adding or removing a recipe
#             rebuilds the graph.
#
# Public helper:
#   package_dependencies(<name> <out_var>)    prerequisites in load order

include_guard(GLOBAL)

if(NOT COMMAND _loader_find_recipe)
    include("${CMAKE_CURRENT_LIST_DIR}/PackageConfig.cmake")
endif()

# Bump when the cache file layout changes: old cache files are rebuilt.
set(_LOADER_DEPGRAPH_FORMAT "1")

# ------------------------------------------------------------
# Recipe inventory
# ------------------------------------------------------------

# Every recipe the loader can see, as two parallel lists (package names and
# recipe files) in lookup priority order: PACKAGE_DIRS first, then the built-in
# directory, matching _loader_find_recipe().
function(_loader_depgraph_recipes out_packages out_files)
    set(_packages "")
    set(_files "")

    foreach(_dir IN LISTS PACKAGE_DIRS LOADER_PACKAGE_DIR)
        if(NOT _dir OR NOT IS_DIRECTORY "${_dir}")
            continue()
        endif()

        file(GLOB _entries LIST_DIRECTORIES true "${_dir}/*")
        foreach(_entry IN LISTS _entries)
            if(NOT IS_DIRECTORY "${_entry}" OR NOT EXISTS "${_entry}/package.cmake")
                continue()
            endif()

            get_filename_component(_name "${_entry}" NAME)
            if("${_name}" IN_LIST _packages)
                # An earlier directory already provides this package.
                continue()
            endif()

            file(TO_CMAKE_PATH "${_entry}/package.cmake" _file)
            list(APPEND _packages "${_name}")
            list(APPEND _files "${_file}")
        endforeach()
    endforeach()

    set(${out_packages} "${_packages}" PARENT_SCOPE)
    set(${out_files} "${_files}" PARENT_SCOPE)
endfunction()

# Cache key of the graph.
function(_loader_depgraph_signature platform out)
    _loader_depgraph_recipes(_packages _files)

    set(_parts "")
    foreach(_dir IN LISTS PACKAGE_DIRS)
        string(APPEND _parts "dir|${_dir}\n")
    endforeach()
    list(LENGTH _files _count)
    if(_count GREATER 0)
        math(EXPR _last "${_count} - 1")
        foreach(_index RANGE 0 ${_last})
            list(GET _files ${_index} _file)
            file(SHA1 "${_file}" _hash)
            string(APPEND _parts "${_file}|${_hash}\n")
        endforeach()
    endif()
    string(APPEND _parts "platform|${platform}\n")
    string(APPEND _parts "format|${_LOADER_DEPGRAPH_FORMAT}\n")

    string(SHA1 _signature "${_parts}")
    set(${out} "${_signature}" PARENT_SCOPE)
endfunction()

# Read PKG_DEPENDS out of one recipe (package.cmake plus its platform override).
# The recipe is executed inside this function's scope, so its top-level variables
# stay isolated; the pkg_<name>_declare() function it defines is kept, exactly as
# a later real include would do.
function(_loader_depgraph_read_depends recipe_dir platform out_deps)
    # The caller may already have a recipe included (load_package() reads the
    # graph right after including one); reset the fields the scan depends on so
    # a recipe only sees its own declarations.
    set(PKG_DEPENDS "")
    set(PKG_METHOD "")
    set(PKG_URLS "")
    set(PKG_SOURCE_URLS "")
    set(PKG_PREBUILT_URLS "")
    set(PKG_TARGETS "")
    set(PKG_FIND_VARS "")
    set(PKG_BUILD_SYSTEM "")
    set(PKG_IMPORT_ONLY "")
    set(PKG_AUTO_DOWNLOAD "")

    include("${recipe_dir}/package.cmake")
    if(platform AND EXISTS "${recipe_dir}/${platform}.cmake")
        include("${recipe_dir}/${platform}.cmake")
    endif()

    set(_deps "")
    if(PKG_DEPENDS)
        set(_deps ${PKG_DEPENDS})
    endif()
    list(REMOVE_DUPLICATES _deps)
    set(${out_deps} "${_deps}" PARENT_SCOPE)
endfunction()

# ------------------------------------------------------------
# Topological order
# ------------------------------------------------------------

# Transitive closure of one package: prerequisites first, the package itself
# last. A package that is already on the current path is a cycle and fails.
function(_loader_depgraph_closure name path out_order)
    if("${name}" IN_LIST path)
        string(REPLACE ";" " -> " _cycle "${path}")
        message(FATAL_ERROR
            "LibraryLoader: dependency cycle detected: ${_cycle} -> ${name}\n"
            "  PKG_DEPENDS must form a directed acyclic graph.")
    endif()

    set(_next "${path}")
    if(_next)
        string(APPEND _next ";${name}")
    else()
        set(_next "${name}")
    endif()

    get_property(_deps GLOBAL PROPERTY "LOADER_DEPGRAPH_DEPS_${name}")
    set(_order "")
    foreach(_dep IN LISTS _deps)
        _loader_depgraph_closure("${_dep}" "${_next}" _dep_order)
        list(APPEND _order ${_dep_order})
    endforeach()
    list(APPEND _order "${name}")

    if(_order)
        list(REMOVE_DUPLICATES _order)
    endif()
    set(${out_order} "${_order}" PARENT_SCOPE)
endfunction()

# ------------------------------------------------------------
# Graph file
# ------------------------------------------------------------

function(_loader_depgraph_cache_file out)
    if(CMAKE_BINARY_DIR)
        set(_dir "${CMAKE_BINARY_DIR}")
    else()
        set(_dir "${CMAKE_CURRENT_BINARY_DIR}")
    endif()
    file(TO_CMAKE_PATH "${_dir}/_loader/dependency-graph.cmake" _file)
    set(${out} "${_file}" PARENT_SCOPE)
endfunction()

# Build the graph, store the prerequisites of every package in global properties
# and write the cache file. The cache file only contains set_property() calls, so
# including it restores the graph without touching any recipe.
function(_loader_depgraph_build out_file signature platform)
    _loader_depgraph_recipes(_packages _files)
    list(LENGTH _packages _count)

    # 1) Direct edges, one property per package.
    set(_edges 0)
    if(_count GREATER 0)
        math(EXPR _last "${_count} - 1")
        foreach(_index RANGE 0 ${_last})
            list(GET _packages ${_index} _name)
            list(GET _files ${_index} _recipe)
            get_filename_component(_recipe_dir "${_recipe}" DIRECTORY)

            _loader_depgraph_read_depends("${_recipe_dir}" "${platform}" _deps_raw)

            # Dependency names are case-insensitive; store the recipe's own
            # spelling so the graph and the loader agree on one name.
            set(_deps "")
            foreach(_dep IN LISTS _deps_raw)
                set(_resolved "")
                string(TOLOWER "${_dep}" _dep_lower)
                foreach(_candidate IN LISTS _packages)
                    string(TOLOWER "${_candidate}" _candidate_lower)
                    if(_candidate_lower STREQUAL _dep_lower)
                        set(_resolved "${_candidate}")
                        break()
                    endif()
                endforeach()

                if(NOT _resolved)
                    message(FATAL_ERROR
                        "LibraryLoader: package '${_name}' depends on '${_dep}', "
                        "which has no recipe\n"
                        "  recipe: ${_recipe}\n"
                        "  known packages: ${_packages}\n"
                        "  additional recipe directories: ${PACKAGE_DIRS}")
                endif()
                list(APPEND _deps "${_resolved}")
            endforeach()
            if(_deps)
                list(REMOVE_DUPLICATES _deps)
                list(LENGTH _deps _dep_count)
                math(EXPR _edges "${_edges} + ${_dep_count}")
            endif()
            set_property(GLOBAL PROPERTY "LOADER_DEPGRAPH_DEPS_${_name}" "${_deps}")
        endforeach()
    endif()

    # 2) Preprocess the transitive prerequisites of every package.
    foreach(_name IN LISTS _packages)
        _loader_depgraph_closure("${_name}" "" _order)
        list(REMOVE_AT _order -1)   # the package itself is the last entry
        set_property(GLOBAL PROPERTY "LOADER_DEPGRAPH_ORDER_${_name}" "${_order}")
    endforeach()

    # 3) Write the cache: set_property() calls only.
    set(_content "# Generated by LibraryLoader: package dependency graph. Do not edit.\n")
    string(APPEND _content "# ${_count} package(s), ${_edges} edge(s), signature ${signature}\n")
    string(APPEND _content "set_property(GLOBAL PROPERTY LOADER_DEPGRAPH_SIGNATURE \"${signature}\")\n")
    string(APPEND _content "set_property(GLOBAL PROPERTY LOADER_DEPGRAPH_PACKAGES \"${_packages}\")\n")
    string(APPEND _content "set_property(GLOBAL PROPERTY LOADER_DEPGRAPH_EDGE_COUNT \"${_edges}\")\n")
    foreach(_name IN LISTS _packages)
        get_property(_deps GLOBAL PROPERTY "LOADER_DEPGRAPH_DEPS_${_name}")
        if(_deps)
            string(APPEND _content
                "set_property(GLOBAL PROPERTY \"LOADER_DEPGRAPH_DEPS_${_name}\" \"${_deps}\")\n")
        endif()
        get_property(_order GLOBAL PROPERTY "LOADER_DEPGRAPH_ORDER_${_name}")
        if(_order)
            string(APPEND _content
                "set_property(GLOBAL PROPERTY \"LOADER_DEPGRAPH_ORDER_${_name}\" \"${_order}\")\n")
        endif()
    endforeach()

    get_filename_component(_out_dir "${out_file}" DIRECTORY)
    file(MAKE_DIRECTORY "${_out_dir}")
    file(WRITE "${out_file}" "${_content}")

    set_property(GLOBAL PROPERTY LOADER_DEPGRAPH_SIGNATURE "${signature}")
    set_property(GLOBAL PROPERTY LOADER_DEPGRAPH_PACKAGES "${_packages}")
    set_property(GLOBAL PROPERTY LOADER_DEPGRAPH_EDGE_COUNT "${_edges}")

    message(STATUS
        "LibraryLoader: dependency graph: ${_count} package(s), ${_edges} edge(s); built ${out_file}")
endfunction()

# ------------------------------------------------------------
# Public entry points
# ------------------------------------------------------------

# Make sure the graph for the current configure run is available: include the
# cached graph when its signature still matches, rebuild it otherwise.
function(_loader_depgraph_ensure)
    get_property(_ready GLOBAL PROPERTY LOADER_DEPGRAPH_READY)
    if(_ready)
        return()
    endif()

    if(COMMAND package_platform)
        package_platform(_platform)
    else()
        # Standalone use (outside LoadPackage.cmake): no platform overrides.
        set(_platform "")
    endif()

    _loader_depgraph_cache_file(_file)
    _loader_depgraph_signature("${_platform}" _signature)

    set(_cached "")
    if(EXISTS "${_file}")
        include("${_file}")
        get_property(_cached GLOBAL PROPERTY LOADER_DEPGRAPH_SIGNATURE)
    endif()

    if(_cached STREQUAL _signature)
        get_property(_packages GLOBAL PROPERTY LOADER_DEPGRAPH_PACKAGES)
        get_property(_edges GLOBAL PROPERTY LOADER_DEPGRAPH_EDGE_COUNT)
        list(LENGTH _packages _count)
        message(STATUS
            "LibraryLoader: dependency graph: ${_count} package(s), ${_edges} edge(s); "
            "cache is up to date")
    else()
        _loader_depgraph_build("${_file}" "${_signature}" "${_platform}")
    endif()

    set_property(GLOBAL PROPERTY LOADER_DEPGRAPH_READY TRUE)
endfunction()

# Prerequisites of one package in load order (transitive, cycle checked).
function(_loader_depgraph_prereqs name out)
    _loader_depgraph_ensure()
    get_property(_order GLOBAL PROPERTY "LOADER_DEPGRAPH_ORDER_${name}")
    set(${out} "${_order}" PARENT_SCOPE)
endfunction()

# Public: <out_var> receives the packages that must be loaded before <name>,
# in load order (transitive prerequisites, excluding <name> itself).
function(package_dependencies name out)
    # Package names are case-insensitive, like load_package().
    _loader_canonical_name("${name}" _canonical_name)
    if(_canonical_name)
        set(name "${_canonical_name}")
    endif()
    _loader_depgraph_prereqs("${name}" _order)
    set(${out} "${_order}" PARENT_SCOPE)
endfunction()
