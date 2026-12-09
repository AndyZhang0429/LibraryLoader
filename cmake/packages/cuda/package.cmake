# CUDA Toolkit: NVIDIA GPU runtime and math libraries (https://developer.nvidia.com/cuda-toolkit)
# The toolkit is installed by NVIDIA's installer, so this package is local/SDK
# only. CUDA_PATH (or the picker) selects the toolkit root, for example
# C:/Program Files/NVIDIA GPU Computing Toolkit/CUDA/v12.8.
#
# Libraries are imported from CUDA_COMPONENTS (cudart by default); the names map
# to CUDA::<name> targets:
#   -DCUDA_COMPONENTS="cudart;cublas;curand"

set(PKG_AUTO_DOWNLOAD OFF)
set(PKG_VERSION "")
set(PKG_SEARCH_ROOTS
    "$ENV{CUDA_PATH}"
    "$ENV{CUDAToolkit_ROOT}"
    "C:/Program Files/NVIDIA GPU Computing Toolkit/CUDA")
set(PKG_LOCATE_HEADER "include/cuda_runtime.h")
set(PKG_LOCATE_GLOBS
    "lib/x64/cudart.lib"
    "lib64/libcudart.so"
    "lib64/libcudart.so.*"
    "lib/x64/cudart_static.lib")

if(NOT DEFINED CUDA_COMPONENTS)
    set(CUDA_COMPONENTS "cudart" CACHE STRING
        "CUDA libraries imported by load_package(cuda)")
endif()

function(pkg_cuda_declare)
    if(TARGET CUDA::cudart)
        return()
    endif()

    find_path(_CUDA_INCLUDE_DIR cuda_runtime.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _CUDA_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_cuda_declare: CUDA headers not found under ${PKG_PREFIX}\n"
            "  expected include/cuda_runtime.h (set CUDA_PATH or use the picker)")
    endif()

    set(_targets "")
    foreach(_component IN LISTS CUDA_COMPONENTS)
        find_library(_CUDA_LIBRARY NAMES "${_component}" "${_component}_static"
            HINTS "${PKG_PREFIX}"
            PATH_SUFFIXES lib/x64 lib64 lib)
        if(NOT _CUDA_LIBRARY)
            message(FATAL_ERROR
                "pkg_cuda_declare: CUDA library '${_component}' not found under ${PKG_PREFIX}\n"
                "  checked: lib/x64, lib64, lib")
        endif()

        add_library("CUDA::${_component}" UNKNOWN IMPORTED GLOBAL)
        set_target_properties("CUDA::${_component}" PROPERTIES
            IMPORTED_LOCATION "${_CUDA_LIBRARY}"
            INTERFACE_INCLUDE_DIRECTORIES "${_CUDA_INCLUDE_DIR}")
        list(APPEND _targets "CUDA::${_component}")
    endforeach()

    set(PKG_TARGETS "${_targets}" PARENT_SCOPE)

    # CUDA_VERSION is major*1000 + minor*10 (12080 -> 12.8).
    _loader_version_from_file("${_CUDA_INCLUDE_DIR}/cuda.h"
        "CUDA_VERSION[ \t]+([0-9]+)" _cuda_version_number)
    if(_cuda_version_number)
        math(EXPR _major "${_cuda_version_number} / 1000")
        math(EXPR _minor "(${_cuda_version_number} % 1000) / 10")
        set(PKG_RESOLVED_VERSION "${_major}.${_minor}" PARENT_SCOPE)
    endif()

    register_package_dlls(
        "${PKG_PREFIX}/bin/*.dll")
endfunction()
