# NRI (NVIDIA Render Interface) for OGSR Engine's xrRender_R4: static libraries NRI, NRI_Shared,
# NRI_D3D11, NRI_D3D12, NRI_VK, and NRI_Validation; no NVAPI, AMD AGS, NVTX, WGPU, NIS, NGX, FFX,
# XeSS, or NRIImGui. Uses vcpkg's directx-headers (Agility SDK 621) instead of fetching the NuGet
# Agility SDK at configure time, and fetches D3D12MA, VMA, and Vulkan-Headers through vcpkg so
# CMake runs fully disconnected.
#
# Patches:
#   vcpkg-build-and-install.patch  adds NRI_USE_VCPKG_DIRECTX_HEADERS (find_package(directx-headers),
#                                  disables NuGet Agility SDK download/copy and NRIAgilitySDK.h write),
#                                  scopes /W4 /WX to BUILD_INTERFACE, and adds NRI_INSTALL rules
#                                  exporting NRI::NRI + static backend libraries and headers under
#                                  include/NRI/.

vcpkg_check_linkage(ONLY_STATIC_LIBRARY)

vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO NVIDIA-RTX/NRI
    REF b42df21708d398399bf080ba990813fd95a6128a
    SHA512 eed3f766ff972b6fe1f1b328f53e80279d0ded280c829b5e68d98451680b18b3ee21748d7cdb40c45c1a309ae1f373f8f9b16b43428fec5a8b38d22be67b1acb
    HEAD_REF main
    PATCHES
        vcpkg-build-and-install.patch
)

vcpkg_from_github(
    OUT_SOURCE_PATH D3D12MA_SOURCE_PATH
    REPO GPUOpen-LibrariesAndSDKs/D3D12MemoryAllocator
    REF 600949266be004553f74c9ef809384380a9d44cf
    SHA512 e28112670349d289e24d8027910251dfc4315ed8ef77a72ca496e2062ee67fb122877d3b29e67ee33f27ee978d49f05eb7e68d977278fb54da356fc28b3d861e
    HEAD_REF master
)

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
    REF d277a0a3cda9c682708c93279f0c72cd6b0ae3f3 # v1.4.369
    SHA512 219c0bca1db0dc2e4762cbaab3fea9feac65f6015802d687bbfe0ba68721342098bf97de49f3502e06736ccae3bf772ac3452663a5779d35e0d614e7d797edbb
    HEAD_REF main
)

vcpkg_cmake_configure(
    SOURCE_PATH "${SOURCE_PATH}"
    OPTIONS
        -DFETCHCONTENT_FULLY_DISCONNECTED=ON
        "-DFETCHCONTENT_SOURCE_DIR_D3D12MA=${D3D12MA_SOURCE_PATH}"
        "-DFETCHCONTENT_SOURCE_DIR_VMA=${VMA_SOURCE_PATH}"
        "-DFETCHCONTENT_SOURCE_DIR_VULKAN_HEADERS=${VULKAN_HEADERS_SOURCE_PATH}"
        -DNRI_STATIC_LIBRARY=ON
        -DNRI_INSTALL=ON
        -DNRI_USE_VCPKG_DIRECTX_HEADERS=ON
        -DNRI_ENABLE_AGILITY_SDK_SUPPORT=ON
        -DNRI_ENABLE_D3D11_SUPPORT=ON
        -DNRI_ENABLE_D3D12_SUPPORT=ON
        -DNRI_ENABLE_VK_SUPPORT=ON
        -DNRI_ENABLE_VALIDATION_SUPPORT=ON
        -DNRI_ENABLE_DEBUG_NAMES_AND_ANNOTATIONS=ON
        -DNRI_STREAMER_THREAD_SAFE=ON
        -DNRI_ENABLE_NONE_SUPPORT=OFF
        -DNRI_ENABLE_WGPU_SUPPORT=OFF
        -DNRI_ENABLE_NVAPI=OFF
        -DNRI_ENABLE_AMDAGS=OFF
        -DNRI_ENABLE_NVTX_SUPPORT=OFF
        -DNRI_ENABLE_IMGUI_EXTENSION=OFF
        -DNRI_ENABLE_NIS_SDK=OFF
        -DNRI_ENABLE_NGX_SDK=OFF
        -DNRI_ENABLE_FFX_SDK=OFF
        -DNRI_ENABLE_XESS_SDK=OFF
        -DCMAKE_INTERPROCEDURAL_OPTIMIZATION_RELEASE=ON
    MAYBE_UNUSED_VARIABLES
        CMAKE_INTERPROCEDURAL_OPTIMIZATION_RELEASE
        FETCHCONTENT_FULLY_DISCONNECTED
        FETCHCONTENT_SOURCE_DIR_D3D12MA
        FETCHCONTENT_SOURCE_DIR_VMA
        FETCHCONTENT_SOURCE_DIR_VULKAN_HEADERS
)
vcpkg_cmake_install()
vcpkg_cmake_config_fixup(PACKAGE_NAME ogsr-nri CONFIG_PATH lib/cmake/ogsr-nri)

file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/debug/include" "${CURRENT_PACKAGES_DIR}/debug/share")

file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/usage" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/LICENSE.txt")
