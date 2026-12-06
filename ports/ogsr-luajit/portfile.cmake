# LuaJIT fork of OGSR Engine. The fork builds with src\msvcbuild.bat; the port adds CMakeLists.txt, which runs the same steps
# (minilua, DynASM, genversion, buildvm, the static library) with the batch file's flags, so the triplet's compiler and flags
# apply as in the other ogsr-* ports. Until 2026-11 the port ran its own copy of msvcbuild.bat (engine_PLAN_vcpkg.md 3ac).
# Release with /GL (-DOGSR_LUAJIT_LTCG=OFF without), embedded debug info (/Z7), /MTd in Debug.
# Installs the Lua headers straight into include\ (the engine includes <lua.hpp>) and LuaJIT.lib.

vcpkg_check_linkage(ONLY_STATIC_LIBRARY)

vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO joye-ramone/luajit2
    REF 3d9ad9989fc2f69859f28f92a42d46f1ae203e3c
    SHA512 ba4163a90f599e2674f493ed6b090269a025b70df560001b47f3b51f0b75753d580694284f6a13c547a2a6a084bd2f423b596f0eaad8de73918ecdc56fac373f
    HEAD_REF xray
)

file(COPY "${CMAKE_CURRENT_LIST_DIR}/CMakeLists.txt" DESTINATION "${SOURCE_PATH}")

vcpkg_cmake_configure(SOURCE_PATH "${SOURCE_PATH}")
vcpkg_cmake_install()

file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/debug/include")

file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/ogsr-luajit-config.cmake" "${CMAKE_CURRENT_LIST_DIR}/usage" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/COPYRIGHT")
