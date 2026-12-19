# Vulkan: the official SDK requires its installer and cannot be downloaded.
# When it is not found, ask_package_path() shows a picker for the SDK root;
# canceling makes configuration fail (no download is attempted).
#
# Recognised layouts:
#   MSYS2        : CMake packages installed under the prefix
#                    share/cmake/VulkanHeaders/VulkanHeadersConfig.cmake
#                    lib/cmake/VulkanLoader/VulkanLoaderConfig.cmake
#                  exporting Vulkan::Headers and Vulkan::Loader
#                  (the files behind them are include/vulkan/vulkan.h,
#                  lib/libvulkan-1.dll.a and bin/vulkan-1.dll)
#   official SDK : Include/vulkan/vulkan.h, Lib/vulkan-1.lib, Bin/vulkan-1.dll
# The MSYS2 packages are judged by their CMake config files, not by library
# names.
# The VULKAN_SDK environment variable points to an SDK root.

set(PKG_TARGETS vulkan::vulkan)
set(PKG_AUTO_DOWNLOAD OFF)

set(PKG_SEARCH_ROOTS "$ENV{VULKAN_SDK}")
set(PKG_LOCATE_HEADER "Include/vulkan/vulkan.h;include/vulkan/vulkan.h")
set(PKG_LOCATE_GLOBS
    "lib*/cmake/VulkanLoader/VulkanLoaderConfig.cmake"
    "lib*/cmake/VulkanHeaders/VulkanHeadersConfig.cmake"
    "share/cmake/VulkanHeaders/VulkanHeadersConfig.cmake"
    "Lib/vulkan-1.lib" "Lib32/vulkan-1.lib")

# Read the SDK version from vulkan_core.h (VK_HEADER_VERSION_COMPLETE).
function(_pkg_vulkan_version_from_header header out)
    set(${out} "" PARENT_SCOPE)
    if(NOT EXISTS "${header}")
        return()
    endif()
    file(READ "${header}" _text)
    set(_major "")
    set(_minor "")
    if(_text MATCHES "VK_HEADER_VERSION_COMPLETE[ \t]+VK_MAKE_API_VERSION\\(0,[ \t]*([0-9]+),[ \t]*([0-9]+),[ \t]*VK_HEADER_VERSION\\)")
        set(_major "${CMAKE_MATCH_1}")
        set(_minor "${CMAKE_MATCH_2}")
    endif()
    if(_major AND _text MATCHES "VK_HEADER_VERSION[ \t]+([0-9]+)")
        set(${out} "${_major}.${_minor}.${CMAKE_MATCH_1}" PARENT_SCOPE)
    endif()
endfunction()

function(pkg_vulkan_declare)
    if(TARGET vulkan::vulkan)
        return()
    endif()

    # 1) CMake package configs (MSYS2 and similar installs). The config files in
    #    lib/cmake and share/cmake are the criterion for the root; the imported
    #    targets they export carry the real include and library paths.
    foreach(_dir IN ITEMS
            "${PKG_PREFIX}/lib/cmake/VulkanLoader"
            "${PKG_PREFIX}/lib64/cmake/VulkanLoader"
            "${PKG_PREFIX}/share/cmake/VulkanLoader")
        if(EXISTS "${_dir}/VulkanLoaderConfig.cmake")
            set(VulkanLoader_DIR "${_dir}" CACHE PATH
                "VulkanLoader CMake package directory" FORCE)
            break()
        endif()
    endforeach()
    foreach(_dir IN ITEMS
            "${PKG_PREFIX}/share/cmake/VulkanHeaders"
            "${PKG_PREFIX}/lib/cmake/VulkanHeaders"
            "${PKG_PREFIX}/lib64/cmake/VulkanHeaders")
        if(EXISTS "${_dir}/VulkanHeadersConfig.cmake")
            set(VulkanHeaders_DIR "${_dir}" CACHE PATH
                "VulkanHeaders CMake package directory" FORCE)
            break()
        endif()
    endforeach()

    if(VulkanLoader_DIR)
        find_package(VulkanLoader CONFIG QUIET)
    endif()
    if(VulkanHeaders_DIR)
        find_package(VulkanHeaders CONFIG QUIET)
    endif()

    if(TARGET Vulkan::Loader)
        add_library(vulkan::vulkan INTERFACE IMPORTED GLOBAL)
        set(_vulkan_libs "Vulkan::Loader")
        if(TARGET Vulkan::Headers)
            list(APPEND _vulkan_libs "Vulkan::Headers")
        elseif(EXISTS "${PKG_PREFIX}/include/vulkan/vulkan.h")
            set_property(TARGET vulkan::vulkan APPEND PROPERTY
                INTERFACE_INCLUDE_DIRECTORIES "${PKG_PREFIX}/include")
        endif()
        set_target_properties(vulkan::vulkan PROPERTIES
            INTERFACE_LINK_LIBRARIES "${_vulkan_libs}")

        set(_vk_version "${VulkanLoader_VERSION}")
        if(NOT _vk_version)
            set(_vk_version "${VulkanHeaders_VERSION}")
        endif()
        if(_vk_version)
            set(PKG_RESOLVED_VERSION "${_vk_version}" PARENT_SCOPE)
        endif()

        register_package_dlls(
            "${PKG_PREFIX}/bin/vulkan-1.dll"
            "${PKG_PREFIX}/bin/libvulkan-1.dll")
        message(STATUS "load_package(vulkan): CMake package VulkanLoader (${_vk_version})")
        return()
    endif()

    # 2) Official SDK root (auto-detected, selected by the user or configured).
    if(PKG_IMPORT_ONLY)
        set(_inc "")
        if(EXISTS "${PKG_PREFIX}/Include/vulkan/vulkan.h")
            set(_inc "${PKG_PREFIX}/Include")
        elseif(EXISTS "${PKG_PREFIX}/include/vulkan/vulkan.h")
            set(_inc "${PKG_PREFIX}/include")
        endif()

        set(_lib "")
        foreach(_candidate
                "${PKG_PREFIX}/Lib/vulkan-1.lib"
                "${PKG_PREFIX}/lib/vulkan-1.lib")
            if(EXISTS "${_candidate}")
                set(_lib "${_candidate}")
                break()
            endif()
        endforeach()

        if(NOT _inc OR NOT _lib)
            message(FATAL_ERROR
                "pkg_vulkan_declare: ${PKG_PREFIX} is not a valid Vulkan SDK or MSYS2 root\n"
                "  MSYS2: install the Vulkan headers and loader packages, which provide\n"
                "    share/cmake/VulkanHeaders/VulkanHeadersConfig.cmake and\n"
                "    lib/cmake/VulkanLoader/VulkanLoaderConfig.cmake\n"
                "  SDK: Include/vulkan/vulkan.h and Lib/vulkan-1.lib\n"
                "  update the vulkan path in ${PACKAGE_CONFIG_FILE}")
        endif()

        file(TO_CMAKE_PATH "${_inc}" _inc)
        file(TO_CMAKE_PATH "${_lib}" _lib)

        add_library(vulkan::vulkan UNKNOWN IMPORTED GLOBAL)
        set_target_properties(vulkan::vulkan PROPERTIES
            IMPORTED_LOCATION "${_lib}"
            INTERFACE_INCLUDE_DIRECTORIES "${_inc}")

        # Report the SDK version for the load_package() range check.
        _pkg_vulkan_version_from_header("${_inc}/vulkan/vulkan_core.h" _vk_version)
        if(_vk_version)
            set(PKG_RESOLVED_VERSION "${_vk_version}" PARENT_SCOPE)
        endif()

        # The SDK ships the loader DLL; System32 usually has one as well.
        register_package_dlls("${PKG_PREFIX}/Bin/vulkan-1.dll")
        message(STATUS "load_package(vulkan): ${_lib}")
        return()
    endif()

    # 3) Fall back to CMake's FindVulkan (reads VULKAN_SDK).
    find_package(Vulkan QUIET)
    if(NOT TARGET Vulkan::Vulkan)
        message(FATAL_ERROR
            "pkg_vulkan_declare: Vulkan SDK not found\n"
            "  set the VULKAN_SDK environment variable, or specify a path for "
            "vulkan in library-loader.json")
    endif()

    add_library(vulkan::vulkan INTERFACE IMPORTED GLOBAL)
    set_target_properties(vulkan::vulkan PROPERTIES
        INTERFACE_LINK_LIBRARIES Vulkan::Vulkan)

    if(VULKAN_INCLUDE_DIR)
        _pkg_vulkan_version_from_header("${VULKAN_INCLUDE_DIR}/vulkan/vulkan_core.h" _vk_version)
        if(_vk_version)
            set(PKG_RESOLVED_VERSION "${_vk_version}" PARENT_SCOPE)
        endif()
    endif()

    message(STATUS "load_package(vulkan): using FindVulkan")
endfunction()
