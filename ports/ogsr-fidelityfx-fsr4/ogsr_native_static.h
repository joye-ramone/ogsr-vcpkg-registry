#pragma once
#include "../Kits/FidelityFX/api/internal/ffx_interface.h"

FfxErrorCode GetResourceSizeFromDescription(FfxDevice device, const FfxCreateResourceDescription* description, uint64_t* sizeInBytes, uint64_t* alignment = nullptr);
FfxErrorCode GetBackendContextGpuMemoryUsage(FfxDevice device, size_t contexts, uint64_t* byteCount);
bool IsNativeDX11Backend(const FfxInterface* backend);

extern "C" FfxErrorCode fsr3UpscalerGetPermutationBlobByIndexDX11(FfxPass pass, uint32_t options, FfxShaderBlob* blob);
extern "C" FfxErrorCode fsr3UpscalerGetPermutationBlobByIndexDX12(FfxPass pass, uint32_t options, FfxShaderBlob* blob);
