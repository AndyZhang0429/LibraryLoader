# Vulkan: the official SDK requires its installer and cannot be downloaded.
# When it is not found, ask_package_path() shows a picker for the SDK root;
# canceling makes configuration fail (no download is attempted).
#
# Two layouts are recognised:
#   official SDK : Include/vulkan/vulkan.h, Lib/vulkan-1.lib, Bin/vulkan-1.dll
#   MSYS2 / MinGW: include/vulkan/vulkan.h, lib/libvulkan-1.dll.a,
#                  bin/libvulkan-1.dll (vulkan-headers + vulkan-loader packages
#                  install into the same prefix)
# The VULKAN_SDK environment variable points to an SDK root.

set(PKG_TARGETS vulkan::vulkan)
set(PKG_AUTO_DOWNLOAD OFF)

set(PKG_SEARCH_ROOTS "$ENV{VULKAN_SDK}")
set(PKG_LOCATE_HEADER "Include/vulkan/vulkan.h;include/vulkan/vulkan.h")
set(PKG_LOCATE_GLOBS
    "Lib/vulkan-1.lib" "Lib32/vulkan-1.lib"
    "lib*/libvulkan-1.dll.a" "lib*/libvulkan-1.a" "lib*/vulkan-1.lib"
    "lib*/libvulkan.dll.a")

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

    # Import directly from the local SDK (auto-detected or user-selected).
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
                "${PKG_PREFIX}/lib/vulkan-1.lib"
                "${PKG_PREFIX}/lib/libvulkan-1.dll.a"
                "${PKG_PREFIX}/lib/libvulkan-1.a"
                "${PKG_PREFIX}/lib/libvulkan.dll.a")
            if(EXISTS "${_candidate}")
                set(_lib "${_candidate}")
                break()
            endif()
        endforeach()
        if(NOT _lib)
            file(GLOB _glob_libs
                "${PKG_PREFIX}/lib*/libvulkan-1.dll.a"
                "${PKG_PREFIX}/lib*/libvulkan-1.a"
                "${PKG_PREFIX}/lib*/vulkan-1.lib"
                "${PKG_PREFIX}/lib*/libvulkan.dll.a")
            if(_glob_libs)
                list(GET _glob_libs 0 _lib)
            endif()
        endif()

        if(NOT _inc OR NOT _lib)
            message(FATAL_ERROR
                "pkg_vulkan_declare: ${PKG_PREFIX} is not a valid Vulkan SDK or MSYS2 root\n"
                "  expected Include/vulkan/vulkan.h (SDK) or include/vulkan/vulkan.h (MSYS2),\n"
                "  with Lib/vulkan-1.lib (SDK) or lib/libvulkan-1.dll.a (MSYS2)\n"
                "  update the vulkan path in library-loader.json")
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

        # The SDK ships Bin/vulkan-1.dll; MSYS2 puts libvulkan-1.dll in bin/.
        register_package_dlls(
            "${PKG_PREFIX}/Bin/vulkan-1.dll"
            "${PKG_PREFIX}/bin/vulkan-1.dll"
            "${PKG_PREFIX}/bin/libvulkan-1.dll"
            "${PKG_PREFIX}/Bin/libvulkan-1.dll")
        message(STATUS "load_package(vulkan): ${_lib}")
        return()
    endif()

    # Fall back to CMake's FindVulkan (reads VULKAN_SDK).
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
