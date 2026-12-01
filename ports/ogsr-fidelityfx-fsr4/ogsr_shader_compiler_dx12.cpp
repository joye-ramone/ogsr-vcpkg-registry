// Generate native FSR3 DXIL and binding reflection from the pinned SDK sources.
#include <d3d12.h>
#include <d3d12shader.h>
#include <dxcapi.h>
#include <wrl/client.h>
#include <array>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>
#include <vector>

using Microsoft::WRL::ComPtr;
namespace fs = std::filesystem;

struct Binding
{
    std::string name;
    UINT slot, count, space;
};
struct Shader
{
    std::vector<uint8_t> code;
    std::array<std::vector<Binding>, 6> bindings;
};
struct Family
{
    std::string name;
    fs::path directory;
    std::vector<std::string> passes;
    std::vector<std::wstring> flags;
    unsigned options, waveBit, halfBit;
};

class Compiler
{
    ComPtr<IDxcUtils> utils;
    ComPtr<IDxcCompiler3> compiler;
    ComPtr<IDxcIncludeHandler> includes;
    std::map<std::string, Shader> cache;

    ComPtr<IDxcResult> Run(const DxcBuffer& source, const std::vector<std::wstring>& args)
    {
        std::vector<LPCWSTR> pointers;
        for (const auto& arg : args) pointers.push_back(arg.c_str());
        ComPtr<IDxcResult> result;
        if (FAILED(compiler->Compile(&source, pointers.data(), static_cast<UINT>(pointers.size()), includes.Get(), IID_PPV_ARGS(&result))))
            throw std::runtime_error("DXC invocation failed");
        HRESULT status;
        if (FAILED(result->GetStatus(&status)) || FAILED(status))
        {
            ComPtr<IDxcBlobUtf8> errors;
            result->GetOutput(DXC_OUT_ERRORS, IID_PPV_ARGS(&errors), nullptr);
            if (errors) std::cerr << errors->GetStringPointer();
            throw std::runtime_error("DXC compilation failed");
        }
        return result;
    }

public:
    Compiler()
    {
        if (FAILED(DxcCreateInstance(CLSID_DxcUtils, IID_PPV_ARGS(&utils))) ||
            FAILED(DxcCreateInstance(CLSID_DxcCompiler, IID_PPV_ARGS(&compiler))) ||
            FAILED(utils->CreateDefaultIncludeHandler(&includes)))
            throw std::runtime_error("Cannot initialize DXC");
    }

    Shader Compile(const fs::path& kit, const Family& family, size_t pass, unsigned permutation)
    {
        const auto file = family.directory / "internal/shaders" / (family.passes[pass] + ".hlsl");
        ComPtr<IDxcBlobEncoding> source;
        if (FAILED(utils->LoadFile(file.c_str(), nullptr, &source)))
            throw std::runtime_error("Cannot read " + file.string());
        DxcBuffer buffer{source->GetBufferPointer(), source->GetBufferSize(), DXC_CP_UTF8};
        bool half = (permutation & family.halfBit) != 0;
        if (family.name != "upscaler" || pass == 0 || pass == 1 || pass == 2 || pass == 5 || pass == 9)
            half = false; // Match the upstream pass-specific precision selection.
        const bool wave64 = (permutation & family.waveBit) != 0;
        std::vector<std::wstring> args = {file.wstring(), L"-E", L"CS", L"-T", wave64 ? L"cs_6_6" : L"cs_6_2", L"-O3", L"-HV", L"2018",
            L"-Wno-for-redefinition", L"-Wno-ambig-lit-shift", L"-DFFX_GPU=1", L"-DFFX_HLSL=1",
            wave64 ? L"-DFFX_HLSL_SM=66" : L"-DFFX_HLSL_SM=62", half ? L"-DFFX_HALF=1" : L"-DFFX_HALF=0",
            L"-I", (family.directory / "include/gpu").wstring(), L"-I", (kit / "api/internal/gpu").wstring()};
        if (half) args.push_back(L"-enable-16bit-types");
        if (wave64) args.push_back(L"-DFFX_PREFER_WAVE64=[WaveSize(64)]");
        if (family.name == "upscaler" || family.name == "interpolation")
        {
            const auto prefix = family.name == "upscaler" ? L"FFX_FSR3UPSCALER_OPTION_" : L"FFX_FRAMEINTERPOLATION_OPTION_";
            for (const auto* option : {L"UPSAMPLE_SAMPLERS_USE_DATA_HALF=0", L"ACCUMULATE_SAMPLERS_USE_DATA_HALF=0", L"REPROJECT_SAMPLERS_USE_DATA_HALF=1", L"POSTPROCESSLOCKSTATUS_SAMPLERS_USE_DATA_HALF=0", L"UPSAMPLE_USE_LANCZOS_TYPE=2"})
                args.push_back(std::wstring(L"-D") + prefix + option);
        }
        for (unsigned bit = 0; bit < family.flags.size(); ++bit)
        {
            if (!family.flags[bit].empty())
                args.push_back(L"-D" + family.flags[bit] + ((permutation & (1u << bit)) ? L"=1" : L"=0"));
        }
        auto preprocessArgs = args;
        preprocessArgs.push_back(L"-P");
        auto preprocessed = Run(buffer, preprocessArgs);
        ComPtr<IDxcBlob> hlsl;
        if (FAILED(preprocessed->GetOutput(DXC_OUT_HLSL, IID_PPV_ARGS(&hlsl), nullptr)) || !hlsl)
            throw std::runtime_error("DXC preprocessing did not produce HLSL");
        std::string key(static_cast<const char*>(hlsl->GetBufferPointer()), hlsl->GetBufferSize());
        key += wave64 ? "wave64" : "default";
        key += half ? "fp16" : "fp32";
        if (const auto it = cache.find(key); it != cache.end())
            return it->second;
        auto result = Run(buffer, args);
        ComPtr<IDxcBlob> object, reflectionData;
        if (FAILED(result->GetOutput(DXC_OUT_OBJECT, IID_PPV_ARGS(&object), nullptr)) || !object ||
            FAILED(result->GetOutput(DXC_OUT_REFLECTION, IID_PPV_ARGS(&reflectionData), nullptr)) || !reflectionData)
            throw std::runtime_error("DXC did not produce bytecode/reflection");
        DxcBuffer reflectBuffer{reflectionData->GetBufferPointer(), reflectionData->GetBufferSize(), 0};
        ComPtr<ID3D12ShaderReflection> reflection;
        if (FAILED(utils->CreateReflection(&reflectBuffer, IID_PPV_ARGS(&reflection))))
            throw std::runtime_error("Cannot reflect DXIL");
        D3D12_SHADER_DESC desc{};
        if (FAILED(reflection->GetDesc(&desc))) throw std::runtime_error("Cannot describe DXIL");
        Shader shader;
        const auto* bytes = static_cast<const uint8_t*>(object->GetBufferPointer());
        shader.code.assign(bytes, bytes + object->GetBufferSize());
        for (UINT index = 0; index < desc.BoundResources; ++index)
        {
            D3D12_SHADER_INPUT_BIND_DESC binding{};
            if (FAILED(reflection->GetResourceBindingDesc(index, &binding))) throw std::runtime_error("Cannot reflect binding");
            unsigned kind;
            switch (binding.Type)
            {
            case D3D_SIT_CBUFFER: kind = 0; break;
            case D3D_SIT_TEXTURE: kind = 1; break;
            case D3D_SIT_UAV_RWTYPED: kind = 2; break;
            case D3D_SIT_STRUCTURED: case D3D_SIT_BYTEADDRESS: kind = 3; break;
            case D3D_SIT_UAV_RWSTRUCTURED: case D3D_SIT_UAV_RWBYTEADDRESS: kind = 4; break;
            case D3D_SIT_SAMPLER: kind = 5; break;
            default: throw std::runtime_error("Unsupported FSR3 binding type");
            }
            shader.bindings[kind].push_back({binding.Name, binding.BindPoint, binding.BindCount, binding.Space});
        }
        cache.emplace(std::move(key), shader);
        return shader;
    }
};

static Family GetFamily(const fs::path& kit, const std::string& name)
{
    if (name == "upscaler")
        return {name, kit / "upscalers/fsr3",
            {"ffx_fsr3upscaler_prepare_inputs_pass", "ffx_fsr3upscaler_luma_pyramid_pass", "ffx_fsr3upscaler_shading_change_pyramid_pass", "ffx_fsr3upscaler_shading_change_pass", "ffx_fsr3upscaler_prepare_reactivity_pass", "ffx_fsr3upscaler_luma_instability_pass", "ffx_fsr3upscaler_accumulate_pass", "ffx_fsr3upscaler_accumulate_pass", "ffx_fsr3upscaler_rcas_pass", "ffx_fsr3upscaler_debug_view_pass", "ffx_fsr3upscaler_autogen_reactive_pass"},
            {L"FFX_FSR3UPSCALER_OPTION_REPROJECT_USE_LANCZOS_TYPE", L"FFX_FSR3UPSCALER_OPTION_HDR_COLOR_INPUT", L"FFX_FSR3UPSCALER_OPTION_LOW_RESOLUTION_MOTION_VECTORS", L"FFX_FSR3UPSCALER_OPTION_JITTERED_MOTION_VECTORS", L"FFX_FSR3UPSCALER_OPTION_INVERTED_DEPTH", L"FFX_FSR3UPSCALER_OPTION_APPLY_SHARPENING"}, 256, 64, 128};
    if (name == "interpolation")
        return {name, kit / "framegeneration/fsr3",
            {"ffx_frameinterpolation_reconstruct_and_dilate_pass", "ffx_frameinterpolation_setup_pass", "ffx_frameinterpolation_reconstruct_previous_depth_pass", "ffx_frameinterpolation_game_motion_vector_field_pass", "ffx_frameinterpolation_optical_flow_vector_field_pass", "ffx_frameinterpolation_disocclusion_mask_pass", "ffx_frameinterpolation_pass", "ffx_frameinterpolation_compute_inpainting_pyramid_pass", "ffx_frameinterpolation_inpainting_pass", "ffx_frameinterpolation_compute_game_vector_field_inpainting_pyramid_pass", "ffx_frameinterpolation_debug_view_pass"},
            {L"FFX_FRAMEINTERPOLATION_OPTION_LOW_RES_MOTION_VECTORS", L"FFX_FRAMEINTERPOLATION_OPTION_JITTER_MOTION_VECTORS", L"FFX_FRAMEINTERPOLATION_OPTION_INVERTED_DEPTH"}, 32, 8, 16};
    if (name == "opticalflow")
        return {name, kit / "framegeneration/fsr3",
            {"ffx_opticalflow_prepare_luma_pass", "ffx_opticalflow_compute_luminance_pyramid_pass", "ffx_opticalflow_generate_scd_histogram_pass", "ffx_opticalflow_compute_scd_divergence_pass", "ffx_opticalflow_compute_optical_flow_advanced_pass_v5", "ffx_opticalflow_filter_optical_flow_pass_v5", "ffx_opticalflow_scale_optical_flow_advanced_pass_v5"},
            {L"", L"", L"FFX_OPTICALFLOW_OPTION_HDR_COLOR_INPUT"}, 8, 1, 2};
    throw std::runtime_error("Unknown shader family");
}

int wmain(int argc, wchar_t** argv)
{
    try
    {
        if (argc != 4) throw std::runtime_error("Expected KIT, family, output");
        const fs::path kit = argv[1], output = argv[3];
        const auto family = GetFamily(kit, fs::path(argv[2]).string());
        Compiler compiler;
        std::vector<Shader> shaders;
        std::map<std::vector<uint8_t>, size_t> unique;
        std::vector<std::vector<size_t>> indices(family.passes.size(), std::vector<size_t>(family.options));
        for (size_t pass = 0; pass < family.passes.size(); ++pass)
        {
            std::cout << "FSR3 DX12: " << family.passes[pass] << std::endl;
            for (unsigned permutation = 0; permutation < family.options; ++permutation)
            {
                auto shader = compiler.Compile(kit, family, pass, permutation);
                auto [it, inserted] = unique.emplace(shader.code, shaders.size());
                indices[pass][permutation] = it->second;
                if (inserted) shaders.push_back(std::move(shader));
            }
        }
        const auto temporary = output.wstring() + L".tmp";
        std::ofstream out(temporary, std::ios::binary | std::ios::trunc);
        out << "// Generated DXIL and reflection; do not commit.\nnamespace FFX_BLOB_FAMILY {\n";
        constexpr const char* names[] = {"ConstantBuffer", "SRVTexture", "UAVTexture", "SRVBuffer", "UAVBuffer", "Sampler"};
        constexpr const char* counts[] = {"cbvCount", "srvTextureCount", "uavTextureCount", "srvBufferCount", "uavBufferCount", "samplerCount"};
        constexpr const char* slots[] = {"boundConstantBuffers", "boundSRVTextures", "boundUAVTextures", "boundSRVBuffers", "boundUAVBuffers", "boundSamplers"};
        for (size_t index = 0; index < shaders.size(); ++index)
        {
            out << "static FfxShaderBlob MakeBlob" << index << "(){\nstatic const uint8_t code[]={";
            for (size_t byte = 0; byte < shaders[index].code.size(); ++byte)
                out << (byte % 32 == 0 ? "\n" : "") << unsigned(shaders[index].code[byte]) << ',';
            out << "};\nFfxShaderBlob blob{}; blob.data=code; blob.size=sizeof(code); blob.entryName=\"CS\";\n";
            for (size_t kind = 0; kind < std::size(names); ++kind)
            {
                const auto& bindings = shaders[index].bindings[kind];
                if (bindings.empty()) continue;
                out << "static const char* names" << kind << "[]={";
                for (const auto& binding : bindings) out << '"' << binding.name << "\",";
                out << "};\nstatic const uint32_t slots" << kind << "[]={";
                for (const auto& binding : bindings) out << binding.slot << ',';
                out << "};\nstatic const uint32_t counts" << kind << "[]={";
                for (const auto& binding : bindings) out << binding.count << ',';
                out << "};\nstatic const uint32_t spaces" << kind << "[]={";
                for (const auto& binding : bindings) out << binding.space << ',';
                out << "};\nblob." << counts[kind] << '=' << bindings.size() << "; blob.bound" << names[kind] << "Names=names" << kind
                    << "; blob." << slots[kind] << "=slots" << kind << "; blob.bound" << names[kind] << "Counts=counts" << kind
                    << "; blob.bound" << names[kind] << "Spaces=spaces" << kind << ";\n";
            }
            out << "return blob;\n}\n";
        }
        out << "static FfxShaderBlob GetShaderBlob(size_t index){\nstatic const FfxShaderBlob blobs[]={\n";
        for (size_t index = 0; index < shaders.size(); ++index) out << "MakeBlob" << index << "(),\n";
        out << "};return blobs[index];}\nstatic const unsigned indices[" << indices.size() << "][" << family.options << "]={\n";
        for (const auto& pass : indices)
        {
            out << '{';
            for (auto index : pass) out << index << ',';
            out << "},\n";
        }
        out << "};}\n";
        out.close();
        if (!out) throw std::runtime_error("Cannot write shader header");
        fs::remove(output);
        fs::rename(temporary, output);
        std::cout << "FSR3 DX12 " << family.name << ": " << shaders.size() << " unique shaders, " << family.options * family.passes.size() << " permutations" << std::endl;
        return 0;
    }
    catch (const std::exception& error)
    {
        std::cerr << error.what() << std::endl;
        return 1;
    }
}
