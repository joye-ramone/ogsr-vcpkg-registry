# LuaJIT fork of OGSR Engine. The fork builds with src\msvcbuild.bat; the port adds CMakeLists.txt, which runs the same steps
# (minilua, DynASM, genversion, buildvm, the static library) with the batch file's flags, so the triplet's compiler and flags
# apply as in the other ogsr-* ports. Until 2026-11 the port ran its own copy of msvcbuild.bat (engine_PLAN_vcpkg.md 3ac).
# Release with /GL (-DOGSR_LUAJIT_LTCG=OFF without), embedded debug info (/Z7), /MTd in Debug.
# Installs the Lua headers straight into include\ (the engine includes <lua.hpp>) and LuaJIT.lib.

vcpkg_check_linkage(ONLY_STATIC_LIBRARY)

vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO joye-ramone/luajit2
    REF 632188a60fb4e532bf16f68092a50859ab03af69
    SHA512 d7cdd1ed2a6703ccee5ee4e162f40f9ca6e17058ff91ddb314a81501e7448323df36aa7dd513c98afd83cdd5155a9c78aaa733638d2ffbd1cce7d159ef6d44bf
    HEAD_REF xray
)

file(COPY "${CMAKE_CURRENT_LIST_DIR}/CMakeLists.txt" DESTINATION "${SOURCE_PATH}")

vcpkg_cmake_configure(SOURCE_PATH "${SOURCE_PATH}")
vcpkg_cmake_install()

file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/debug/include")

file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/ogsr-luajit-config.cmake" "${CMAKE_CURRENT_LIST_DIR}/usage" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/COPYRIGHT")
