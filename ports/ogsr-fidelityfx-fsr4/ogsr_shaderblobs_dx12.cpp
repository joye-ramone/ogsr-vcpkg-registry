#include "../Kits/FidelityFX/upscalers/fsr3/internal/ffx_fsr3upscaler_shaderblobs.h"
#include "../Kits/FidelityFX/framegeneration/fsr3/internal/ffx_frameinterpolation_shaderblobs.h"
#include "../Kits/FidelityFX/framegeneration/fsr3/internal/ffx_opticalflow_shaderblobs.h"

#define FFX_BLOB_FAMILY upscaler
#include "fsr3_upscaler_dx12.h"
#undef FFX_BLOB_FAMILY
#define FFX_BLOB_FAMILY interpolation
#include "fsr3_interpolation_dx12.h"
#undef FFX_BLOB_FAMILY
#define FFX_BLOB_FAMILY opticalflow
#include "fsr3_opticalflow_dx12.h"
#undef FFX_BLOB_FAMILY

extern "C" FfxErrorCode fsr3UpscalerGetPermutationBlobByIndexDX12(FfxPass pass, uint32_t options, FfxShaderBlob* blob)
{
    FFX_RETURN_ON_ERROR(blob, FFX_ERROR_INVALID_POINTER);
    *blob = {};
    FFX_RETURN_ON_ERROR(pass < FFX_FSR3UPSCALER_PASS_TCR_AUTOGENERATE && options < 256, FFX_ERROR_INVALID_ARGUMENT);
    *blob = upscaler::GetShaderBlob(upscaler::indices[pass][options]);
    return FFX_OK;
}

FfxErrorCode frameInterpolationGetPermutationBlobByIndex(FfxFrameInterpolationPass pass, uint32_t options, FfxShaderBlob* blob)
{
    FFX_RETURN_ON_ERROR(blob, FFX_ERROR_INVALID_POINTER);
    *blob = {};
    FFX_RETURN_ON_ERROR(pass < FFX_FRAMEINTERPOLATION_PASS_COUNT && options < 32, FFX_ERROR_INVALID_ARGUMENT);
    *blob = interpolation::GetShaderBlob(interpolation::indices[pass][options]);
    return FFX_OK;
}

FfxErrorCode opticalflowGetPermutationBlobByIndex(FfxOpticalflowPass pass, uint32_t options, FfxShaderBlob* blob)
{
    FFX_RETURN_ON_ERROR(blob, FFX_ERROR_INVALID_POINTER);
    *blob = {};
    FFX_RETURN_ON_ERROR(pass < FFX_OPTICALFLOW_PASS_COUNT && options < 8, FFX_ERROR_INVALID_ARGUMENT);
    *blob = opticalflow::GetShaderBlob(opticalflow::indices[pass][options]);
    return FFX_OK;
}

FfxErrorCode frameInterpolationIsWave64(uint32_t options, bool& result)
{
    result = (options & 8) != 0;
    return FFX_OK;
}

FfxErrorCode opticalflowIsWave64(uint32_t options, bool& result)
{
    result = (options & 1) != 0;
    return FFX_OK;
}
