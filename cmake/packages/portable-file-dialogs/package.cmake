# portable-file-dialogs: cross-platform native file dialogs, single header
# (https://github.com/samhocevar/portable-file-dialogs)
# Header-only package: the Windows backend is COM-based; on Linux zenity or
# kdialog is used at runtime.

set(PKG_METHOD headers)
set(PKG_DOWNLOAD_TIMEOUT 600)
set(PKG_TARGETS portable-file-dialogs::portable-file-dialogs)
set(PKG_VERSION "0.1.0")
set(PKG_LOCATE_HEADER "include/portable-file-dialogs.h")
set(PKG_HEADERS "portable-file-dialogs.h")
set(PKG_SOURCE_URLS
    "https://github.com/samhocevar/portable-file-dialogs/archive/refs/tags/0.1.0.tar.gz")

function(pkg_portable_file_dialogs_declare)
    if(TARGET portable-file-dialogs::portable-file-dialogs)
        return()
    endif()

    find_path(_PFD_INCLUDE_DIR portable-file-dialogs.h
        HINTS "${PKG_PREFIX}"
        PATH_SUFFIXES include)

    if(NOT _PFD_INCLUDE_DIR)
        message(FATAL_ERROR
            "pkg_portable_file_dialogs_declare: portable-file-dialogs.h not found under ${PKG_PREFIX}")
    endif()

    add_library(portable-file-dialogs::portable-file-dialogs INTERFACE IMPORTED GLOBAL)
    set_target_properties(portable-file-dialogs::portable-file-dialogs PROPERTIES
        INTERFACE_INCLUDE_DIRECTORIES "${_PFD_INCLUDE_DIR}")

    if(WIN32)
        set_property(TARGET portable-file-dialogs::portable-file-dialogs APPEND PROPERTY
            INTERFACE_LINK_LIBRARIES "ole32;uuid;shell32;comdlg32;user32")
    endif()
endfunction()
