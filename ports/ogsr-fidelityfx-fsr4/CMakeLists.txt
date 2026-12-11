cmake_minimum_required(VERSION 3.24)
project(ogsr-fidelityfx-fsr4 LANGUAGES C CXX)

set(KIT "${CMAKE_CURRENT_SOURCE_DIR}/../Kits/FidelityFX")
set(DX11 "${KIT}/backend/dx11")
set(DX12 "${KIT}/backend/dx12")
set(UPSCALER "${KIT}/upscalers/fsr3")
set(FG "${KIT}/framegeneration/fsr3")
set(GENERATED "${CMAKE_CURRENT_BINARY_DIR}/generated")
file(MAKE_DIRECTORY "${GENERATED}")
file(WRITE "${GENERATED}/git_hash_branch.h" "// OGSR source build\n")

set(OGSR_DXC_ROOT "" CACHE PATH "Host directx-dxc installation")
find_path(DXC_INCLUDE_DIR dxcapi.h HINTS "${OGSR_DXC_ROOT}/include/directx-dxc" REQUIRED)
find_library(DXC_LIBRARY dxcompiler HINTS "${OGSR_DXC_ROOT}/lib" REQUIRED)
add_executable(ffx_shader_compiler_dx12 EXCLUDE_FROM_ALL ogsr_shader_compiler_dx12.cpp longpaths.manifest)
target_compile_features(ffx_shader_compiler_dx12 PRIVATE cxx_std_17)
target_compile_definitions(ffx_shader_compiler_dx12 PRIVATE NOMINMAX)
target_include_directories(ffx_shader_compiler_dx12 PRIVATE "${DXC_INCLUDE_DIR}")
target_link_libraries(ffx_shader_compiler_dx12 PRIVATE "${DXC_LIBRARY}" dxguid)
foreach(dll dxcompiler dxil)
    find_file(DXC_${dll}_DLL "${dll}.dll" HINTS "${OGSR_DXC_ROOT}/tools/directx-dxc" "${OGSR_DXC_ROOT}/bin" REQUIRED)
    add_custom_command(TARGET ffx_shader_compiler_dx12 POST_BUILD COMMAND "${CMAKE_COMMAND}" -E copy_if_different "${DXC_${dll}_DLL}" "$<TARGET_FILE_DIR:ffx_shader_compiler_dx12>" VERBATIM)
endforeach()

add_executable(ffx_shader_compiler_dx11 EXCLUDE_FROM_ALL "${DX11}/ffx_shader_compiler_dx11.cpp")
target_compile_features(ffx_shader_compiler_dx11 PRIVATE cxx_std_17)
target_compile_definitions(ffx_shader_compiler_dx11 PRIVATE NOMINMAX)
target_link_libraries(ffx_shader_compiler_dx11 PRIVATE d3dcompiler dxguid)
file(GLOB_RECURSE SHADER_INPUTS CONFIGURE_DEPENDS "${KIT}/api/internal/gpu/*.h" "${UPSCALER}/include/gpu/*.h" "${UPSCALER}/internal/shaders/*.hlsl" "${FG}/include/gpu/*.h" "${FG}/internal/shaders/*.hlsl")
set(DX11_BLOBS "${GENERATED}/ffx_fsr3upscaler_dx11_permutations.h")
add_custom_command(OUTPUT "${DX11_BLOBS}"
    COMMAND ffx_shader_compiler_dx11 "${UPSCALER}" "${KIT}/api/internal/gpu" "${DX11_BLOBS}"
    DEPENDS ffx_shader_compiler_dx11 ${SHADER_INPUTS} VERBATIM)
foreach(family upscaler interpolation opticalflow)
    set(blob "${GENERATED}/fsr3_${family}_dx12.h")
    add_custom_command(OUTPUT "${blob}"
        COMMAND ffx_shader_compiler_dx12 "${KIT}" ${family} "${blob}"
        DEPENDS ffx_shader_compiler_dx12 ${SHADER_INPUTS} VERBATIM)
    list(APPEND DX12_BLOBS "${blob}")
endforeach()

add_library(ffx4_common STATIC "${KIT}/api/internal/ffx_assert.cpp" "${KIT}/api/internal/ffx_message.cpp" "${KIT}/api/internal/ffx_object_management.cpp" "${UPSCALER}/internal/ffx_fsr3upscaler.cpp" ogsr_native_static.cpp)
add_library(ffx4_backend_dx11 STATIC "${DX11}/ffx_dx11.cpp" "${DX11}/DXBCChecksum.c" "${DX11}/md5.c" "${DX11}/ffx_fsr3upscaler_shaderblobs_dx11.cpp" "${DX11_BLOBS}")
target_compile_definitions(ffx4_backend_dx11 PRIVATE fsr3UpscalerGetPermutationBlobByIndex=fsr3UpscalerGetPermutationBlobByIndexDX11 fsr3UpscalerIsWave64=fsr3UpscalerIsWave64DX11)
target_link_libraries(ffx4_backend_dx11 PUBLIC d3d11 dxguid)
add_library(ffx4_backend_dx12 STATIC "${DX12}/ffx_dx12.cpp" ogsr_shaderblobs_dx12.cpp ${DX12_BLOBS})
target_link_libraries(ffx4_backend_dx12 PUBLIC d3d12 dxgi dxguid)
add_library(ffx4_framegeneration STATIC "${FG}/internal/ffx_frameinterpolation.cpp" "${FG}/internal/ffx_opticalflow.cpp"
    "${FG}/dx12/FrameInterpolationSwapchainDX12.cpp" "${FG}/dx12/FrameInterpolationSwapchainDX12_DebugPacing.cpp"
    "${FG}/dx12/FrameInterpolationSwapchainDX12_Helpers.cpp" "${FG}/dx12/FrameInterpolationSwapchainDX12_UiComposition.cpp")
target_link_libraries(ffx4_framegeneration PUBLIC d3d12 dxgi dxguid winmm dwmapi)

option(OGSR_FFX_LTCG "Build Release with /GL" ON)
set(FFX_TARGETS ffx4_common ffx4_backend_dx11 ffx4_backend_dx12 ffx4_framegeneration)
foreach(target ${FFX_TARGETS})
    target_compile_features(${target} PUBLIC cxx_std_20)
    target_compile_definitions(${target} PUBLIC FFX_GCC PRIVATE NOMINMAX UNICODE _UNICODE)
    target_compile_options(${target} PRIVATE /fp:fast)
    target_include_directories(${target} PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}" "${GENERATED}" PUBLIC "$<BUILD_INTERFACE:${KIT}>" "$<INSTALL_INTERFACE:include/ogsr-fidelityfx-fsr4>")
    set_target_properties(${target} PROPERTIES INTERPROCEDURAL_OPTIMIZATION_RELEASE ${OGSR_FFX_LTCG})
endforeach()
foreach(target ffx4_common ffx4_backend_dx12 ffx4_framegeneration)
    target_compile_definitions(${target} PRIVATE FFX_BACKEND_DX12)
endforeach()
set_target_properties(ffx4_common PROPERTIES EXPORT_NAME common)
set_target_properties(ffx4_backend_dx11 PROPERTIES EXPORT_NAME backend_dx11)
set_target_properties(ffx4_backend_dx12 PROPERTIES EXPORT_NAME backend_dx12)
set_target_properties(ffx4_framegeneration PROPERTIES EXPORT_NAME framegeneration)

# All native objects are safe to link together. The common upscaler routes its
# shader blobs using the backend interface; the DX11/DX12 blobs
# have distinct symbols. Both aggregate targets retain all routing dependencies.
foreach(api dx11 dx12)
    add_library(ffx4_fsr3_${api} INTERFACE)
    set_target_properties(ffx4_fsr3_${api} PROPERTIES EXPORT_NAME fsr3_${api})
    target_link_libraries(ffx4_fsr3_${api} INTERFACE ffx4_common ffx4_backend_dx11 ffx4_backend_dx12 ffx4_framegeneration)
endforeach()

include(CMakePackageConfigHelpers)
install(TARGETS ${FFX_TARGETS} ffx4_fsr3_dx11 ffx4_fsr3_dx12 EXPORT ogsr-fidelityfx-fsr4-targets ARCHIVE DESTINATION lib)
install(EXPORT ogsr-fidelityfx-fsr4-targets NAMESPACE ogsr::ffx4:: DESTINATION share/ogsr-fidelityfx-fsr4)
foreach(directory api upscalers framegeneration)
    install(DIRECTORY "${KIT}/${directory}" DESTINATION include/ogsr-fidelityfx-fsr4 FILES_MATCHING PATTERN "*.h" PATTERN "*.hpp" PATTERN "shaders" EXCLUDE)
endforeach()
foreach(api dx11 dx12)
    install(DIRECTORY "${KIT}/backend/${api}" DESTINATION include/ogsr-fidelityfx-fsr4/backend FILES_MATCHING PATTERN "*.h")
endforeach()
install(FILES "${KIT}/signedbin/amd_fidelityfx_loader_dx12.lib" DESTINATION lib)
install(FILES "${KIT}/signedbin/amd_fidelityfx_loader_dx12.dll" "${KIT}/signedbin/amd_fidelityfx_upscaler_dx12.dll" "${KIT}/signedbin/amd_fidelityfx_framegeneration_dx12.dll" DESTINATION bin)
install(FILES
    "${KIT}/signedbin/amd_fidelityfx_loader_vk.dll"
    "${KIT}/signedbin/amd_fidelityfx_upscaler_vk.dll"
    "${KIT}/signedbin/amd_fidelityfx_framegeneration_vk.dll"
    DESTINATION bin)
configure_package_config_file(ogsr-fidelityfx-fsr4-config.cmake.in "${CMAKE_CURRENT_BINARY_DIR}/ogsr-fidelityfx-fsr4-config.cmake" INSTALL_DESTINATION share/ogsr-fidelityfx-fsr4)
install(FILES "${CMAKE_CURRENT_BINARY_DIR}/ogsr-fidelityfx-fsr4-config.cmake" DESTINATION share/ogsr-fidelityfx-fsr4)
