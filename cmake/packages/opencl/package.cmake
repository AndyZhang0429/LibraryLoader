# OpenCL: heterogeneous compute API (https://www.khronos.org/opencl/)
# The ICD loader and headers come with the GPU driver or a vendor SDK
# (NVIDIA CUDA, Intel oneAPI/OpenCL SDK, AMD), so this package is local only:
# the picker asks for the SDK prefix when nothing is found.

set(PKG_AUTO_DOWNLOAD OFF)
set(PKG_VERSION "")
set(PKG_TARGETS OpenCL::OpenCL)
set(PKG_SEARCH_ROOTS
    "$ENV{OPENCL_ROOT}"
    "$ENV{INTELOCLSDKROOT}"
    "$ENV{CUDA_PATH}"
    "C:/Program Files/NVIDIA GPU Computing Toolkit/CUDA"
    "C:/Program Files (x86)/Intel/OpenCL SDK"
    "C:/Program Files/AMD")
set(PKG_LOCATE_HEADER "include/CL/cl.h")
set(PKG_LOCATE_GLOBS
    "lib*/OpenCL.lib"
    "lib*/libOpenCL.*"
    "x86_64/OpenCL.lib"
    "lib/x64/OpenCL.lib")

function(pkg_opencl_declare)
    if(TARGET OpenCL::OpenCL)
        return()
    endif()

    find_path(_OPENCL_INCLUDE_DIR CL/cl.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)
    find_library(_OPENCL_LIBRARY NAMES OpenCL opencl
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES lib lib64 x86_64 lib/x64)

    if(NOT _OPENCL_INCLUDE_DIR OR NOT _OPENCL_LIBRARY)
        message(FATAL_ERROR
            "pkg_opencl_declare: OpenCL not found under ${PKG_PREFIX}\n"
            "  include: ${_OPENCL_INCLUDE_DIR}\n"
            "  library: ${_OPENCL_LIBRARY}")
    endif()

    add_library(OpenCL::OpenCL UNKNOWN IMPORTED GLOBAL)
    set_target_properties(OpenCL::OpenCL PROPERTIES
        IMPORTED_LOCATION "${_OPENCL_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${_OPENCL_INCLUDE_DIR}")

    # The OpenCL headers have no loader version macro; cached installs would use
    # PKG_VERSION, this package is local only so ranges need NONE.
    register_package_dlls("${PKG_PREFIX}/bin/OpenCL.dll")
endfunction()
