vcpkg_check_linkage(ONLY_STATIC_LIBRARY)
set(VCPKG_POLICY_DLLS_IN_STATIC_LIBRARY enabled)
set(VCPKG_POLICY_DLLS_WITHOUT_LIBS enabled)

vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO OGSR/FidelityFX-SDK
    REF c352a4abad1c45df7ba44ae46ffa1083bb77f196
    SHA512 46f038598838d04bf4b02efc3ce3bbc1951a3b0b9c08fc75218b8b7d1cb606d86cf70a040060b7431a01aa2205af347f77adb82e93526206a101239709af93c8
    HEAD_REF release-FSR4-4.1-ogsr
    PATCHES native-static.patch
)

file(COPY
    "${CMAKE_CURRENT_LIST_DIR}/CMakeLists.txt"
    "${CMAKE_CURRENT_LIST_DIR}/ogsr-fidelityfx-fsr4-config.cmake.in"
    "${CMAKE_CURRENT_LIST_DIR}/ogsr_native_static.h"
    "${CMAKE_CURRENT_LIST_DIR}/ogsr_native_static.cpp"
    "${CMAKE_CURRENT_LIST_DIR}/ogsr_shaderblobs_dx12.cpp"
    "${CMAKE_CURRENT_LIST_DIR}/ogsr_shader_compiler_dx12.cpp"
    "${CMAKE_CURRENT_LIST_DIR}/longpaths.manifest"
    DESTINATION "${SOURCE_PATH}/ogsr")

vcpkg_cmake_configure(SOURCE_PATH "${SOURCE_PATH}/ogsr"
    OPTIONS "-DOGSR_DXC_ROOT=${CURRENT_HOST_INSTALLED_DIR}" "-DCMAKE_INTERMEDIATE_DIR_STRATEGY=SHORT"
    MAYBE_UNUSED_VARIABLES CMAKE_INTERMEDIATE_DIR_STRATEGY)
vcpkg_cmake_install()
vcpkg_cmake_config_fixup()

file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/debug/include" "${CURRENT_PACKAGES_DIR}/debug/share")
file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/usage" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/docs/license.md" "${SOURCE_PATH}/3rdpartynotice.md")
