# NRI (NVIDIA Render Interface) for OGSR Engine's xrRender_R4: static libraries NRI, NRI_Shared, NRI_NONE, NRI_D3D11, NRI_D3D12 and
# NRI_Validation; no AMD AGS, NVTX, WGPU, Metal, NIS, NGX, FFX, XeSS or NRIImGui. Uses vcpkg's directx-headers instead of fetching the
# NuGet Agility SDK at configure time, and fetches NRI's other dependencies through vcpkg at the commits NRI pins, so CMake runs fully
# disconnected. D3D12 Memory Allocator is always a port download: NRI compiles D3D12MemAlloc.cpp inside its own unit with its own
# settings, so vcpkg's built d3d12-memory-allocator does not fit.
#
# Features:
#   vulkan (default)  NRI_VK.lib; VMA and Vulkan-Headers as port downloads. A consumer on MSBuild's vcpkg integration links every
#                     installed library: one that has no Vulkan path asks for the port without its default features.
#   nvapi             NRI built with NVAPI, plus NVAPI's nvapi64.lib and headers (<nvapi/nvapi.h>). Without it NRI's D3D11 command
#                     buffers are always emulated (recorded into a buffer, replayed on the immediate context at submit); with it they
#                     are real deferred contexts on NVIDIA GPUs. NRI turns NVAPI on for a device the application made only when the
#                     application has called NvAPI_Initialize itself and says so with DeviceCreationD3D11Desc / D3D12Desc::
#                     disableNVAPIInitialization (Source/D3D11/DeviceD3D11.hpp, InitializeNvExt): hence the installed headers.
#
# Agility SDK: NRI_ENABLE_AGILITY_SDK_SUPPORT is on (without it NRI stays on ID3D12Device8, compiles its enhanced barrier path out and
# maps MemoryLocation::DEVICE_UPLOAD to a plain upload heap). No Agility runtime is installed and NRIAgilitySDK.h (the D3D12SDKVersion /
# D3D12SDKPath exports) is not written: the consumer runs on the OS runtime. NRI_AGILITY_SDK_VERSION_MAJOR is the D3D12_SDK_VERSION of
# the directx-headers the port is built against.
#
# Patches:
#   vcpkg-build-and-install.patch  adds NRI_USE_VCPKG_DIRECTX_HEADERS (find_package(directx-headers), disables NuGet Agility SDK
#                                  download/copy and NRIAgilitySDK.h write), scopes /W4 /WX to BUILD_INTERFACE, and adds NRI_INSTALL
#                                  rules exporting NRI::NRI + static backend libraries and headers under include/NRI/.
#   d3d-register-spaces.patch      NRI's validation layer takes register spaces that repeat on the D3D backends: an engine whose HLSL
#                                  declares no space has the root constant buffers, each stage's texture set and the sampler set of a
#                                  pipeline layout all in space 0. The backends need no change: D3D12 takes the spaces as given and
#                                  groups ranges by stage, D3D11 does not read them. Vulkan's check is kept.
#   vulkan-present-mode-log.patch          logs the selected Vulkan swapchain present mode.
#   vulkan-loader-override.patch           lets a Vulkan consumer supply a vkGetInstanceProcAddr callback for vendor integrations.
#   vulkan-descriptor-heap-tables.patch    maps descriptor set tables via VK_DESCRIPTOR_MAPPING_SOURCE_HEAP_WITH_PUSH_INDEX_EXT and adds CmdSetDescriptorTable to DescriptorHeapInterface so all Vulkan pipelines can run on VK_EXT_descriptor_heap without mixing VkDescriptorSet.
#   vulkan-unified-image-layouts.patch     adds disableVKUnifiedImageLayouts to DeviceCreationDesc and uses VK_IMAGE_LAYOUT_GENERAL for Vulkan transfer commands (CopyTexture, ResolveTexture, UploadBufferToTexture, ReadbackTextureToBuffer) when VK_KHR_unified_image_layouts is active.
# Source edits (vcpkg_replace_string, CMakeLists.txt only): no /WX (a port must not fail on a new compiler's warnings), no /Zi in
# Release (vcpkg's /Z7 keeps the debug info inside the libraries).

vcpkg_check_linkage(ONLY_STATIC_LIBRARY)

vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO NVIDIA-RTX/NRI
    REF d96edbe4a0c34131c9bbdd0d3a5ade457911809c # 2026-12-18, NRI_VERSION 193
    SHA512 3074711ff2608a9f4d8d05538571620dfda89f8bda7867df29938805b5a910a7f508111a032e764bd1c58fb470e1559d70b7ba6fe48b617c15fa636a63898fb0
    HEAD_REF main
    PATCHES
        vcpkg-build-and-install.patch
        d3d-register-spaces.patch
        vulkan-present-mode-log.patch
        vulkan-loader-override.patch
        vulkan-descriptor-heap-tables.patch
        vulkan-unified-image-layouts.patch
)

vcpkg_from_github(
    OUT_SOURCE_PATH D3D12MA_SOURCE_PATH
    REPO GPUOpen-LibrariesAndSDKs/D3D12MemoryAllocator
    REF effc7adce42a12b4fec956826baaff19d7e26b19 # NRI's CMakeLists.txt, "D3D12 MA"
    SHA512 c38e0451dad77fa9aec1977b2c671b7fef403ce3a1d9d68b514328929f7af877c544f82efd87b8b966397a32d7f090f820e57e7e23afd4610913af771bcb2922
    HEAD_REF master
)
set(NRI_LICENSES "${SOURCE_PATH}/LICENSE.txt" "${D3D12MA_SOURCE_PATH}/LICENSE.txt")
set(NRI_FEATURE_OPTIONS "")
set(NRI_FEATURE_UNUSED "")

if("vulkan" IN_LIST FEATURES)
    vcpkg_from_github(
        OUT_SOURCE_PATH VMA_SOURCE_PATH
        REPO GPUOpen-LibrariesAndSDKs/VulkanMemoryAllocator
        REF 0f1a757da579831283413295cc7f3b47eb521c77
        SHA512 b5bcab3335446366f13a534c33c1f5a28b736abe4342715e364e46035698fbf5e6f8611a32fa5f0a8ec55749d941d0d04958fe6744fefb92f8f20fc080e78120
        HEAD_REF master
    )

    vcpkg_from_github(
        OUT_SOURCE_PATH VULKAN_HEADERS_SOURCE_PATH
        REPO KhronosGroup/Vulkan-Headers
        REF 27673755cc88467e5d201001df7152475275a97f # v1.4.371
        SHA512 4017f9df5ab0eef0e71fecd19ed86283bac2ccfe8f472796bcca03bcafd2de76491cc89dbcd7fa5e141af6fe32830f5512023352b81f49ee1e47f30a3479fc5f
        HEAD_REF main
    )
    list(APPEND NRI_FEATURE_OPTIONS
        -DNRI_ENABLE_VK_SUPPORT=ON
        "-DFETCHCONTENT_SOURCE_DIR_VMA=${VMA_SOURCE_PATH}"
        "-DFETCHCONTENT_SOURCE_DIR_VULKAN_HEADERS=${VULKAN_HEADERS_SOURCE_PATH}"
    )
    list(APPEND NRI_FEATURE_UNUSED FETCHCONTENT_SOURCE_DIR_VMA FETCHCONTENT_SOURCE_DIR_VULKAN_HEADERS)
    list(APPEND NRI_LICENSES "${VMA_SOURCE_PATH}/LICENSE.txt" "${VULKAN_HEADERS_SOURCE_PATH}/LICENSE.md")
else()
    list(APPEND NRI_FEATURE_OPTIONS -DNRI_ENABLE_VK_SUPPORT=OFF)
endif()

if("nvapi" IN_LIST FEATURES)
    vcpkg_from_github(
        OUT_SOURCE_PATH NVAPI_SOURCE_PATH
        REPO NVIDIA/nvapi
        REF 51e5aae4bc40c3ccd3fb7d4dfd94256e7bfc496e # NRI's CMakeLists.txt, "NV API"
        SHA512 001a52098d1f65dbd079582ea3b76b8715a9abcba258f0f92717b48fd1f0b38f1cb6c381e9445601259e33e6230dd0c116d7ad25b65c83e00d398fa94558930f
        HEAD_REF main
    )
    list(APPEND NRI_FEATURE_OPTIONS -DNRI_ENABLE_NVAPI=ON "-DNRI_NVAPI_CUSTOM_PATH=${NVAPI_SOURCE_PATH}")
    list(APPEND NRI_LICENSES "${NVAPI_SOURCE_PATH}/License.txt")
else()
    list(APPEND NRI_FEATURE_OPTIONS -DNRI_ENABLE_NVAPI=OFF)
endif()

# NRI_AGILITY_SDK_VERSION_MAJOR: the version of the headers NRI is compiled against, not upstream's nuget default
file(STRINGS "${CURRENT_INSTALLED_DIR}/include/directx/d3d12.h" sdk_version_line REGEX "#define[ \t]+D3D12_SDK_VERSION[ \t]")
string(REGEX MATCH "D3D12_SDK_VERSION[ \t]*\\([ \t]*([0-9]+)" sdk_version_match "${sdk_version_line}")
set(D3D12_SDK_VERSION "${CMAKE_MATCH_1}")
if(NOT D3D12_SDK_VERSION)
    message(FATAL_ERROR "ogsr-nri: D3D12_SDK_VERSION not found in directx-headers' d3d12.h")
endif()
message(STATUS "ogsr-nri: D3D12 headers from directx-headers, D3D12_SDK_VERSION ${D3D12_SDK_VERSION}")

vcpkg_replace_string("${SOURCE_PATH}/CMakeLists.txt" "            /WX\n" "")
vcpkg_replace_string("${SOURCE_PATH}/CMakeLists.txt" "            $<$<CONFIG:Release>:/Zi>\n" "")

vcpkg_cmake_configure(
    SOURCE_PATH "${SOURCE_PATH}"
    OPTIONS
        -DFETCHCONTENT_FULLY_DISCONNECTED=ON
        "-DFETCHCONTENT_SOURCE_DIR_D3D12MA=${D3D12MA_SOURCE_PATH}"
        -DNRI_STATIC_LIBRARY=ON
        -DNRI_INSTALL=ON
        -DNRI_USE_VCPKG_DIRECTX_HEADERS=ON
        -DNRI_ENABLE_AGILITY_SDK_SUPPORT=ON
        -DNRI_AGILITY_SDK_VERSION_MAJOR=${D3D12_SDK_VERSION}
        -DNRI_ENABLE_D3D11_SUPPORT=ON
        -DNRI_ENABLE_D3D12_SUPPORT=ON
        -DNRI_ENABLE_NONE_SUPPORT=ON
        -DNRI_ENABLE_VALIDATION_SUPPORT=ON
        -DNRI_ENABLE_DEBUG_NAMES_AND_ANNOTATIONS=ON
        -DNRI_STREAMER_THREAD_SAFE=ON
        -DNRI_ENABLE_WGPU_SUPPORT=OFF
        -DNRI_ENABLE_AMDAGS=OFF
        -DNRI_ENABLE_NVTX_SUPPORT=OFF
        -DNRI_ENABLE_IMGUI_EXTENSION=OFF
        -DNRI_ENABLE_NIS_SDK=OFF
        -DNRI_ENABLE_NGX_SDK=OFF
        -DNRI_ENABLE_FFX_SDK=OFF
        -DNRI_ENABLE_XESS_SDK=OFF
        -DCMAKE_INTERPROCEDURAL_OPTIMIZATION_RELEASE=ON
        ${NRI_FEATURE_OPTIONS}
    MAYBE_UNUSED_VARIABLES
        CMAKE_INTERPROCEDURAL_OPTIMIZATION_RELEASE
        FETCHCONTENT_FULLY_DISCONNECTED
        FETCHCONTENT_SOURCE_DIR_D3D12MA
        ${NRI_FEATURE_UNUSED}
)
vcpkg_cmake_install()
vcpkg_cmake_config_fixup(PACKAGE_NAME ogsr-nri CONFIG_PATH lib/cmake/ogsr-nri)

file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/debug/include" "${CURRENT_PACKAGES_DIR}/debug/share")

if("nvapi" IN_LIST FEATURES)
    # NVAPI: one prebuilt static library for both configurations (it names no CRT library), its headers as <nvapi/nvapi.h>
    if(NOT DEFINED VCPKG_BUILD_TYPE OR VCPKG_BUILD_TYPE STREQUAL "release")
        file(INSTALL "${NVAPI_SOURCE_PATH}/amd64/nvapi64.lib" DESTINATION "${CURRENT_PACKAGES_DIR}/lib")
    endif()
    if(NOT DEFINED VCPKG_BUILD_TYPE OR VCPKG_BUILD_TYPE STREQUAL "debug")
        file(INSTALL "${NVAPI_SOURCE_PATH}/amd64/nvapi64.lib" DESTINATION "${CURRENT_PACKAGES_DIR}/debug/lib")
    endif()
    file(GLOB NVAPI_HEADERS "${NVAPI_SOURCE_PATH}/*.h")
    file(INSTALL ${NVAPI_HEADERS} DESTINATION "${CURRENT_PACKAGES_DIR}/include/nvapi")

    # the exported targets name the library NRI was linked with by its path in the build tree: the installed copy instead
    file(TO_CMAKE_PATH "${NVAPI_SOURCE_PATH}/amd64/nvapi64.lib" NVAPI_BUILD_LIB)
    vcpkg_replace_string("${CURRENT_PACKAGES_DIR}/share/ogsr-nri/ogsr-nri-targets.cmake" "${NVAPI_BUILD_LIB}" "\${_IMPORT_PREFIX}/lib/nvapi64.lib" IGNORE_UNCHANGED)
endif()

file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/usage" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
vcpkg_install_copyright(FILE_LIST ${NRI_LICENSES})
