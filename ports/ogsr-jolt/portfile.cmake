# Jolt Physics for OGSR Engine (the Jolt backend, OGSR_Engine agent/physics_PLAN_jolt_backend.md): a static library, built with
# Jolt's own Build/CMakeLists.txt and these choices:
# - /fp:precise instead of Jolt's /fp:fast (MSVC, non-deterministic builds): repeatable runs, the engine's xrPhysics is /fp:precise too.
#   JPH_CROSS_PLATFORM_DETERMINISTIC stays off (it gives up FMA and costs speed); same exe + same inputs = same result is enough.
# - AVX2, FMA, F16C, LZCNT / TZCNT, AVX-512 off: with Ninja the USE_* options emit nothing (Jolt.cmake reads CMAKE_VS_PLATFORM_NAME);
#   the triplet's /arch:AVX2 turns them on through Jolt/Core/Core.h, as in the engine.
# - JPH_EXTERNAL_PROFILE: zones go to ProfileStartMeasurement / ProfileEndMeasurement, which the engine points at Tracy.
# - JPH_DEBUG_RENDERER on (the level debug draw of bodies and constraints), JPH_OBJECT_STREAM off, asserts off, FP exceptions code off.
# - RTTI on as in the engine (Jolt has its own RTTI; /GR keeps the vtables of classes the engine derives from the same in both).
# - No GPU compute (DX12 / Vulkan / Metal / CPU compute), no samples, viewer, tests or performance test.
# - active-edges.patch (OGSR): CollideShapeSettings / PhysicsSettings::mActiveEdgeMovementMaxPenetration (a deep body contact at an
#   inactive edge takes the triangle normal whatever the movement: a box resting on a flat floor's shared edge with a deep overlap sank
#   through it) and MeshShapeSettings::mActiveEdgesGiven (active edges from the caller: a level cut into tiles keeps its seams inactive).
#   Both off by default (Jolt's behaviour). OGSR_Engine agent/physics_PLAN_jolt_backend.md 15.6.8.
# - contact-impulses.patch (OGSR): ContactSettings::mReportImpulses and ContactListener::OnContactImpulses (the normal and friction
#   impulses a contact applied in the step, reported from the velocity solve for the contacts that asked for it: element fracture reads
#   the contact forces on its bodies, as ODE's contact feedback). Off unless a contact asks. OGSR_Engine agent/physics_PLAN_jolt_backend.md 15.7.3.
# The JPH_* defines below are part of Jolt's ABI (JPH_VERSION_ID, checked by RegisterTypes): every engine file that includes Jolt
# must define the same ones (see usage).

vcpkg_check_linkage(ONLY_STATIC_LIBRARY)

vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO jrouwe/JoltPhysics
    REF 9e53a3f9022842df8379c0df95ebfe501465287f # v5.7.0-21
    SHA512 d653f7e1a5e8a6292426e94755e766226c6e2b4ec286fe0ed3541e1d1ec3d8f2037558e97f463647220a9b26ba6d5ea45bc4b8d57ab62a3d999d03a790eda3ee
    HEAD_REF master
    PATCHES
        active-edges.patch
        contact-impulses.patch
)

# Jolt picks /fp:fast for MSVC unless CROSS_PLATFORM_DETERMINISTIC: keep /fp:precise without the deterministic code paths
vcpkg_replace_string("${SOURCE_PATH}/Build/CMakeLists.txt" "add_compile_options(/fp:fast)" "add_compile_options(/fp:precise)")
# Without exceptions Jolt/Core/Core.h defines _HAS_EXCEPTIONS=0 before its sources include the STL. The engine builds without /EH too but
# keeps the STL default (_HAS_EXCEPTIONS=1: its precompiled headers include the STL first), so the STL exception classes differed between
# Jolt.lib and the engine (link warning C4743: std::system_error's vtable 32 vs 24 bytes) and the linker kept one of the two. The engine's
# STL configuration here too (exceptions stay off: no /EH).
vcpkg_replace_string("${SOURCE_PATH}/Build/CMakeLists.txt" "add_compile_options(/wd4577)" "add_compile_options(/wd4577)\n\t\tadd_compile_definitions(_HAS_EXCEPTIONS=1)")

vcpkg_cmake_configure(
    SOURCE_PATH "${SOURCE_PATH}/Build"
    OPTIONS
        -DTARGET_UNIT_TESTS=OFF
        -DTARGET_HELLO_WORLD=OFF
        -DTARGET_PERFORMANCE_TEST=OFF
        -DTARGET_SAMPLES=OFF
        -DTARGET_VIEWER=OFF
        -DENABLE_ALL_WARNINGS=OFF
        -DENABLE_INSTALL=ON
        -DJPH_BUILD_SHARED_LIBS=OFF
        -DUSE_STATIC_MSVC_RUNTIME_LIBRARY=ON
        -DOVERRIDE_CXX_FLAGS=ON
        -DINTERPROCEDURAL_OPTIMIZATION=ON
        -DGENERATE_DEBUG_SYMBOLS=OFF
        -DDOUBLE_PRECISION=OFF
        -DCROSS_PLATFORM_DETERMINISTIC=OFF
        -DFLOATING_POINT_EXCEPTIONS_ENABLED=OFF
        -DCPP_EXCEPTIONS_ENABLED=OFF
        -DCPP_RTTI_ENABLED=ON
        -DUSE_ASSERTS=OFF
        -DOBJECT_LAYER_BITS=16
        -DUSE_SSE4_1=ON
        -DUSE_SSE4_2=ON
        -DUSE_AVX=ON
        -DUSE_AVX2=ON
        -DUSE_AVX512=OFF
        -DUSE_LZCNT=ON
        -DUSE_TZCNT=ON
        -DUSE_F16C=ON
        -DUSE_FMADD=ON
        -DDEBUG_RENDERER_IN_DEBUG_AND_RELEASE=ON
        -DPROFILER_IN_DEBUG_AND_RELEASE=ON
        -DJPH_USE_EXTERNAL_PROFILE=ON
        -DDISABLE_CUSTOM_ALLOCATOR=OFF
        -DENABLE_OBJECT_STREAM=OFF
        -DJPH_USE_DX12=OFF
        -DJPH_USE_VK=OFF
        -DJPH_USE_MTL=OFF
        -DJPH_USE_CPU_COMPUTE=OFF
)
vcpkg_cmake_install()
vcpkg_cmake_config_fixup(CONFIG_PATH lib/cmake/Jolt PACKAGE_NAME jolt)

file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/debug/include" "${CURRENT_PACKAGES_DIR}/debug/share")

file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/usage" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/LICENSE")
