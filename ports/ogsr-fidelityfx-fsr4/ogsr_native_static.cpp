#include "ogsr_native_static.h"
#include "../Kits/FidelityFX/backend/dx12/ffx_dx12.h"
#include <wrl/client.h>

FfxErrorCode CreateBackendContextDX11(FfxInterface*, FfxEffect, FfxEffectBindlessConfig*, FfxUInt32*);

bool IsNativeDX11Backend(const FfxInterface* backend)
{
    return backend && backend->fpCreateBackendContext == CreateBackendContextDX11;
}

// The native memory-query API accepts an untyped device. Check the COM interface
// before using DX12 allocation queries; DX11 has no equivalent allocation query.
FfxErrorCode GetResourceSizeFromDescription(FfxDevice device, const FfxCreateResourceDescription* description, uint64_t* sizeInBytes, uint64_t* alignment)
{
    FFX_RETURN_ON_ERROR(device && description && sizeInBytes, FFX_ERROR_INVALID_POINTER);
    *sizeInBytes = 0;
    if (alignment)
        *alignment = 0;
    Microsoft::WRL::ComPtr<ID3D12Device> native;
    FFX_RETURN_ON_ERROR(SUCCEEDED(reinterpret_cast<IUnknown*>(device)->QueryInterface(IID_PPV_ARGS(&native))), FFX_ERROR_BACKEND_API_ERROR);
    return ffxGetResourceSizeFromDescriptionDX12(device, description, sizeInBytes, alignment);
}

FfxErrorCode GetBackendContextGpuMemoryUsage(FfxDevice device, size_t contexts, uint64_t* byteCount)
{
    FFX_RETURN_ON_ERROR(device && byteCount, FFX_ERROR_INVALID_POINTER);
    *byteCount = 0;
    Microsoft::WRL::ComPtr<ID3D12Device> native;
    FFX_RETURN_ON_ERROR(SUCCEEDED(reinterpret_cast<IUnknown*>(device)->QueryInterface(IID_PPV_ARGS(&native))), FFX_ERROR_BACKEND_API_ERROR);
    return ffxGetBackendContextGpuMemoryUsageDX12(device, contexts, byteCount);
}
