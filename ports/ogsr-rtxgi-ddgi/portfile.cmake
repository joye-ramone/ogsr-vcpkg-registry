# SDK-only release: no sample assets, Agility/DXC downloads, PIX, or native API resource ownership.
vcpkg_check_linkage(ONLY_STATIC_LIBRARY)
vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO NVIDIAGameWorks/RTXGI-DDGI
    REF a74b68ff8a99cd4290b1275d80220a3274e409d5 # v1.3.7-sdk-only
    SHA512 126ec7d0b0408571da0b2cc91cff9d57cc67820143ce0a253e91a70423fe0f1809b34540d62afb8a02c90db7b72eab7741d9415b849648ee968a2d6d7e1250e4
    HEAD_REF main
)
file(COPY "${CMAKE_CURRENT_LIST_DIR}/CMakeLists.txt" "${CMAKE_CURRENT_LIST_DIR}/ogsr-rtxgi-ddgi-config.cmake.in" DESTINATION "${SOURCE_PATH}")
vcpkg_cmake_configure(SOURCE_PATH "${SOURCE_PATH}")
vcpkg_cmake_install()
vcpkg_cmake_config_fixup()
file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/debug/include" "${CURRENT_PACKAGES_DIR}/debug/share")
file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/usage" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/License.txt")
