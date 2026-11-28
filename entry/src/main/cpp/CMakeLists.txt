cmake_minimum_required(VERSION 3.16)

project(pvzportable LANGUAGES C CXX)

if(DEFINED PACKAGE_FIND_FILE)
    include(${PACKAGE_FIND_FILE})
endif()

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(CMAKE_CXX_SCAN_FOR_MODULES OFF)

set(CMAKE_CURRENT_SOURCE_DIR_SAVED ${CMAKE_CURRENT_SOURCE_DIR})
set(THIRD_PARTY_DIR ${CMAKE_CURRENT_SOURCE_DIR}/third_party)
set(PVZP_ROOT ${CMAKE_CURRENT_SOURCE_DIR}/../../../../PvZ-Portable-main)

# Strip local directory names from __FILE__/assert/debug strings in shipped libs.
get_filename_component(PROJ_ROOT ${CMAKE_CURRENT_SOURCE_DIR}/../../../.. ABSOLUTE)
add_compile_options(-ffile-prefix-map=${PROJ_ROOT}=.)
if(DEFINED ENV{DEVECO_SDK_HOME})
    add_compile_options(-ffile-prefix-map=$ENV{DEVECO_SDK_HOME}=hmos-sdk)
endif()
# Keep build-tree paths out of RPATH (they end up in .dynstr of the shipped .so).
set(CMAKE_SKIP_BUILD_RPATH ON)

if(NOT EXISTS ${PVZP_ROOT}/src/main.cpp)
    message(FATAL_ERROR "PvZ game sources not found at ${PVZP_ROOT}")
endif()

find_package(ZLIB REQUIRED)
find_package(Threads REQUIRED)

# ---------------------------------------------------------------------------
# SDL3 (OpenHarmony backend, built as shared libSDL3.so for the XComponent)
# ---------------------------------------------------------------------------
set(SDL_SHARED ON CACHE BOOL "" FORCE)
set(SDL_STATIC OFF CACHE BOOL "" FORCE)
set(SDL_TESTS OFF CACHE BOOL "" FORCE)
set(SDL_EXAMPLES OFF CACHE BOOL "" FORCE)
set(SDL_INSTALL OFF CACHE BOOL "" FORCE)
set(SDL_OPENGLES ON CACHE BOOL "" FORCE)
set(SDL_VULKAN OFF CACHE BOOL "" FORCE)
set(SDL_CAMERA OFF CACHE BOOL "" FORCE)
add_subdirectory(${THIRD_PARTY_DIR}/SDL ${CMAKE_CURRENT_BINARY_DIR}/SDL EXCLUDE_FROM_ALL)

# ---------------------------------------------------------------------------
# SDL3_mixer (static; only self-contained decoders: WAV/AIFF/VOC/AU/MP3/Vorbis)
# ---------------------------------------------------------------------------
set(BUILD_SHARED_LIBS OFF)
set(SDLMIXER_VENDORED OFF CACHE BOOL "" FORCE)
set(SDLMIXER_TESTS OFF CACHE BOOL "" FORCE)
set(SDLMIXER_EXAMPLES OFF CACHE BOOL "" FORCE)
set(SDLMIXER_INSTALL OFF CACHE BOOL "" FORCE)
set(SDLMIXER_FLAC OFF CACHE BOOL "" FORCE)
set(SDLMIXER_GME OFF CACHE BOOL "" FORCE)
set(SDLMIXER_MOD OFF CACHE BOOL "" FORCE)
set(SDLMIXER_MP3 ON CACHE BOOL "" FORCE)
set(SDLMIXER_MP3_DRMP3 ON CACHE BOOL "" FORCE)
set(SDLMIXER_MP3_MPG123 OFF CACHE BOOL "" FORCE)
set(SDLMIXER_MIDI OFF CACHE BOOL "" FORCE)
set(SDLMIXER_OPUS OFF CACHE BOOL "" FORCE)
set(SDLMIXER_VORBIS_STB ON CACHE BOOL "" FORCE)
set(SDLMIXER_VORBIS_VORBISFILE OFF CACHE BOOL "" FORCE)
set(SDLMIXER_VORBIS_TREMOR OFF CACHE BOOL "" FORCE)
set(SDLMIXER_WAVPACK OFF CACHE BOOL "" FORCE)
add_subdirectory(${THIRD_PARTY_DIR}/SDL_mixer ${CMAKE_CURRENT_BINARY_DIR}/SDL_mixer EXCLUDE_FROM_ALL)

# ---------------------------------------------------------------------------
# libpng (static)
# ---------------------------------------------------------------------------
set(PNG_SHARED OFF CACHE BOOL "" FORCE)
set(PNG_STATIC ON CACHE BOOL "" FORCE)
set(PNG_TESTS OFF CACHE BOOL "" FORCE)
set(PNG_TOOLS OFF CACHE BOOL "" FORCE)
set(PNG_EXECUTABLES OFF CACHE BOOL "" FORCE)
set(PNG_HARDWARE_OPTIMIZATIONS OFF CACHE BOOL "" FORCE)
add_subdirectory(${THIRD_PARTY_DIR}/libpng ${CMAKE_CURRENT_BINARY_DIR}/libpng EXCLUDE_FROM_ALL)

# ---------------------------------------------------------------------------
# libjpeg-turbo (static, no SIMD)
# ---------------------------------------------------------------------------
set(ENABLE_SHARED OFF CACHE BOOL "" FORCE)
set(ENABLE_STATIC ON CACHE BOOL "" FORCE)
set(WITH_SIMD OFF CACHE BOOL "" FORCE)
set(WITH_TURBOJPEG OFF CACHE BOOL "" FORCE)
set(WITH_TOOLS OFF CACHE BOOL "" FORCE)
set(WITH_TESTS OFF CACHE BOOL "" FORCE)
set(WITH_FUZZ OFF CACHE BOOL "" FORCE)
# libjpeg-turbo validates GNUInstallDirs defaults; a stale cache can leave them blank.
set(CMAKE_INSTALL_DOCDIR "doc" CACHE PATH "Documentation root" FORCE)
set(CMAKE_INSTALL_MANDIR "man" CACHE PATH "Manual pages" FORCE)
add_subdirectory(${THIRD_PARTY_DIR}/libjpeg-turbo ${CMAKE_CURRENT_BINARY_DIR}/libjpeg-turbo EXCLUDE_FROM_ALL)

# ---------------------------------------------------------------------------
# fmt ({fmt} stands in for std::format, missing from OHOS libc++ 15)
# ---------------------------------------------------------------------------
add_library(fmt STATIC ${THIRD_PARTY_DIR}/fmt/src/format.cc)
target_include_directories(fmt PUBLIC ${THIRD_PARTY_DIR}/fmt/include)
set_target_properties(fmt PROPERTIES CXX_STANDARD 17 CXX_STANDARD_REQUIRED ON)

# ---------------------------------------------------------------------------
# libopenmpt 0.8.10 (static; upstream autotools source drop, no CMake of its own)
# ---------------------------------------------------------------------------
set(OPENMPT_DIR ${THIRD_PARTY_DIR}/openmpt)

file(GLOB OPENMPT_SOURCES CONFIGURE_DEPENDS
    ${OPENMPT_DIR}/common/*.cpp
    ${OPENMPT_DIR}/sounddsp/*.cpp
    ${OPENMPT_DIR}/soundlib/*.cpp
    ${OPENMPT_DIR}/soundlib/plugins/*.cpp
    ${OPENMPT_DIR}/soundlib/plugins/dmo/*.cpp
    ${OPENMPT_DIR}/libopenmpt/libopenmpt_c.cpp
    ${OPENMPT_DIR}/libopenmpt/libopenmpt_cxx.cpp
    ${OPENMPT_DIR}/libopenmpt/libopenmpt_ext_impl.cpp
    ${OPENMPT_DIR}/libopenmpt/libopenmpt_impl.cpp
    ${OPENMPT_DIR}/include/minimp3/minimp3.c
    ${OPENMPT_DIR}/include/stb_vorbis/stb_vorbis.c
)

# SDL3_mixer also bundles stb_vorbis, so prefix OpenMPT's copy to avoid
# duplicate global symbols when both are linked into libmain.so.
set(OPENMPT_STBV_SYMBOLS
    stb_vorbis_close
    stb_vorbis_decode_filename
    stb_vorbis_decode_frame_pushdata
    stb_vorbis_decode_memory
    stb_vorbis_flush_pushdata
    stb_vorbis_get_comment
    stb_vorbis_get_error
    stb_vorbis_get_file_offset
    stb_vorbis_get_frame_float
    stb_vorbis_get_frame_short
    stb_vorbis_get_frame_short_interleaved
    stb_vorbis_get_info
    stb_vorbis_get_sample_offset
    stb_vorbis_get_samples_float
    stb_vorbis_get_samples_float_interleaved
    stb_vorbis_get_samples_short
    stb_vorbis_get_samples_short_interleaved
    stb_vorbis_open_file
    stb_vorbis_open_file_section
    stb_vorbis_open_filename
    stb_vorbis_open_memory
    stb_vorbis_open_pushdata
    stb_vorbis_seek
    stb_vorbis_seek_frame
    stb_vorbis_seek_start
    stb_vorbis_stream_length_in_samples
    stb_vorbis_stream_length_in_seconds
)
set(OPENMPT_STBV_DEFINITIONS)
foreach(SYM IN LISTS OPENMPT_STBV_SYMBOLS)
    list(APPEND OPENMPT_STBV_DEFINITIONS "${SYM}=omp_${SYM}")
endforeach()

add_library(openmpt STATIC ${OPENMPT_SOURCES})
target_compile_definitions(openmpt PRIVATE
    LIBOPENMPT_BUILD
    MPT_WITH_ZLIB
    MPT_WITH_MINIMP3
    MPT_WITH_STBVORBIS
    ${OPENMPT_STBV_DEFINITIONS}
)
target_include_directories(openmpt PUBLIC
    ${OPENMPT_DIR}
)
target_include_directories(openmpt PRIVATE
    ${OPENMPT_DIR}/src
    ${OPENMPT_DIR}/common
    ${OPENMPT_DIR}/include
    ${OPENMPT_DIR}/build/svn_version
)
target_link_libraries(openmpt PUBLIC ZLIB::ZLIB)
set_target_properties(openmpt PROPERTIES CXX_STANDARD 17 CXX_STANDARD_REQUIRED ON)

# ---------------------------------------------------------------------------
# PvZ game (libmain.so, entry point SDL_main called by libSDL3.so)
# ---------------------------------------------------------------------------
# Upstream generates ProjectVersion.h from CMake/ProjectVersion.cmake; the
# source drop is not a git checkout, so use its fallback version values.
set(PVZP_VERSION "0.1")
set(PVZP_BUILD_NUMBER 1)
set(PVZP_COMMIT_DATE "unknown")
file(MAKE_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}/pvzp)
configure_file(${PVZP_ROOT}/CMake/ProjectVersion.h.in
    ${CMAKE_CURRENT_BINARY_DIR}/pvzp/ProjectVersion.h @ONLY)

file(GLOB PVZP_SOURCES CONFIGURE_DEPENDS
    ${PVZP_ROOT}/src/*.cpp
    ${PVZP_ROOT}/src/SexyAppFramework/*.cpp
    ${PVZP_ROOT}/src/SexyAppFramework/graphics/*.cpp
    ${PVZP_ROOT}/src/SexyAppFramework/imagelib/*.cpp
    ${PVZP_ROOT}/src/SexyAppFramework/misc/*.cpp
    ${PVZP_ROOT}/src/SexyAppFramework/paklib/*.cpp
    ${PVZP_ROOT}/src/SexyAppFramework/sound/*.cpp
    ${PVZP_ROOT}/src/SexyAppFramework/widget/*.cpp
    ${PVZP_ROOT}/src/SexyAppFramework/fcaseopen/*.c
    ${PVZP_ROOT}/src/PvzpLib/*.cpp
    ${PVZP_ROOT}/src/Lawn/*.cpp
    ${PVZP_ROOT}/src/Lawn/Widget/*.cpp
    ${PVZP_ROOT}/src/Lawn/System/*.cpp
)
list(APPEND PVZP_SOURCES
    ${PVZP_ROOT}/src/SexyAppFramework/platform/default/Window.cpp
    ${PVZP_ROOT}/src/SexyAppFramework/platform/default/Input.cpp
    ${PVZP_ROOT}/src/SexyAppFramework/platform/default/OhosSystemFont.cpp
)

add_library(main SHARED ${PVZP_SOURCES})
set_target_properties(main PROPERTIES
    OUTPUT_NAME "main"
    CXX_STANDARD 20
    CXX_STANDARD_REQUIRED ON
    CXX_EXTENSIONS OFF
)
target_include_directories(main PRIVATE
    ${PVZP_ROOT}/src
    ${PVZP_ROOT}/src/SexyAppFramework
    ${PVZP_ROOT}/src/SexyAppFramework/graphics
    ${PVZP_ROOT}/src/SexyAppFramework/platform/default
    ${OPENMPT_DIR}
    ${THIRD_PARTY_DIR}/libjpeg-turbo/src
    ${CMAKE_CURRENT_BINARY_DIR}/libjpeg-turbo
    ${CMAKE_CURRENT_BINARY_DIR}/pvzp
)
target_link_libraries(main PRIVATE
    SDL3::SDL3
    SDL3_mixer::SDL3_mixer
    openmpt
    png_static
    jpeg-static
    fmt
    ZLIB::ZLIB
    Threads::Threads
    native_drawing
)
target_compile_options(main PRIVATE
    -include "${CMAKE_CURRENT_SOURCE_DIR}/ohos_format_shim.h"
)