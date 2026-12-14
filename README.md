# OGSR vcpkg registry

vcpkg ports for the third-party libraries of OGSR Engine (forks and custom builds). Native libraries are static, Windows x64 only; some ports also provide vendor runtime DLLs.

Updating a package or adding a new one: `AGENTS.md`.

## Packages

| Package | Version | Source |
|---|---|---|
| `ogsr-luajit` | 2026-12-06#1 | https://github.com/joye-ramone/luajit2 (`xray`, openresty `v2.1-agentzh` merged 2026-11-18) |
| `ogsr-ode` | 2026-11-18 | https://github.com/joye-ramone/ode_xray (`xray_v2`) |
| `ogsr-libsquashfs` | 2024-03-24 | https://github.com/AgentD/squashfs-tools-ng (`master`) |
| `ogsr-directxtex` | 2026-11-21 | https://github.com/microsoft/DirectXTex (`main`, 1 OGSR patch in the port: `LoadFromDDSStream` / `InputStream`, formerly the solbjorn/DirectXTex fork) |
| `ogsr-nvidia-dlss` | 310.9.16 | https://github.com/NVIDIA/DLSS (`v310.9.16`) |
| `ogsr-fidelityfx-fsr3` | 2026-11-29 | https://github.com/OGSR/FidelityFX-SDK (`release-FSR3-3.1.4-ogsr`: SDK 1.1.4, FSR 3.1.4, metarutaiga's DX11 backend) |
| `ogsr-fidelityfx-fsr4` | 2026-12-01#2 | https://github.com/OGSR/FidelityFX-SDK (`release-FSR4-4.1-ogsr`: SDK 2.4.0, static FSR3 SR on DX11/DX12 and FG on DX12; signed FSR3/FSR4 SR/FG runtimes on DX12 and Vulkan; shaders generated during the package build with a long-path-aware DX12 compiler) |
| `ogsr-tracy` | 2026-11-05#1 | https://github.com/wolfpld/tracy (`v0.15.0`, protocol 83) |
| `ogsr-nvrhi` | 2026-11-10#7 | https://github.com/NVIDIA-RTX/NVRHI (`7094759`, before DX11 removal; 28 OGSR patches: DX11 compatibility and binding cost, DX12 state/lifetime fixes, indexed indirect root constants and compute Work Graphs, concurrent descriptor heap growth, buffer/texture UAV clears after self-triggered heap growth, query-safe Work Graph state invalidation, deduplicated explicit state references) |
| `ogsr-nri` | 2026-12-07#3 | https://github.com/NVIDIA-RTX/NRI (`b42df21`, v192+ with `SwapChainD3D11`/`D3D12` wrappers and striped `PipelineCacheD3D12` locks; static D3D11, D3D12, NONE, and Validation libraries; features: `vulkan` (default: `NRI_VK`, vcpkg-fetched VMA and Vulkan-Headers), `nvapi` (NVAPI for D3D11 deferred contexts, installs `nvapi64.lib` and `<nvapi/nvapi.h>`); uses vcpkg `directx-headers` in place of the Agility SDK nuget and vcpkg-fetched D3D12MA; patches for CMake install, D3D register spaces, Vulkan loader overrides, present mode logging and descriptor-heap table mappings; no AMD AGS, NVTX, WGPU, NIS, NGX, FFX, or XeSS) |
| `ogsr-rtxgi-ddgi` | 1.3.7 | https://github.com/NVIDIAGameWorks/RTXGI-DDGI (`v1.3.7-sdk-only`, `a74b68ff`: static CPU volume/math library, official HLSL, left-handed Y-up; GPU resources and dispatch owned by NVRHI in the engine) |
| `ogsr-streamline` | 2.14.16 | https://github.com/NVIDIA-RTX/Streamline (SDK release archive `v2.14.16`: headers and the signed DLLs for DLSS Frame Generation, Reflex, PCL; one header fix in the portfile) |
| `ogsr-imgui` | 1.93.0 | https://github.com/ocornut/imgui (`v1.93.0-docking`: core + docking + imgui_stdlib, no backends; `imconfig.h` with `IMGUI_ENABLE_TEST_ENGINE` item hooks and `IM_ASSERT` in Release, both defined by the consumer) |
| `ogsr-moc` | 2026-09-07 | https://github.com/GameTechDev/MaskedOcclusionCulling (`master`: the rasterizer only, SSE4.1 / AVX2 picked at run time, per-file `/arch` as upstream requires; no CullingThreadpool, no frame recorder) |
| `ogsr-jolt` | 2026-11-26#3 | https://github.com/jrouwe/JoltPhysics (`master` after `v5.7.0`: static, `/fp:precise`, AVX2 from the triplet, external profiler hooks, debug renderer, RTTI on, no exceptions with the engine's STL setting `_HAS_EXCEPTIONS=1`; no object stream, asserts, GPU compute, samples or tests; OGSR patches `active-edges.patch`, `contact-impulses.patch`) |

Each port is pinned to one commit of its source; the exact commit is `REF` in `ports/<package>/portfile.cmake`.

## Adding it to an engine fork

1. `vcpkg-configuration.json` next to `vcpkg.json`: add the registry. `baseline` is a commit of this repo (the latest: `git ls-remote https://github.com/joye-ramone/ogsr-vcpkg-registry.git main`).

   ```json
   {
     "registries": [
       {
         "kind": "git",
         "repository": "https://github.com/joye-ramone/ogsr-vcpkg-registry.git",
         "baseline": "<commit>",
         "packages": [ "ogsr-*" ]
       }
     ],
     "overlay-triplets": [ "./ogsr-triplets" ]
   }
   ```

2. `vcpkg.json`: add the packages to `dependencies`.

   ```json
   "dependencies": [ "ogsr-luajit", "ogsr-ode", "ogsr-libsquashfs", "ogsr-directxtex", "ogsr-nvidia-dlss", "ogsr-fidelityfx-fsr3", "ogsr-tracy" ]
   ```

3. Build with a static triplet (`x64-windows-static` or `x64-windows-static-asan` from the engine's `ogsr-triplets`) and the same Visual Studio version that builds the engine (Release libs use `/GL`).

4. Engine side:
   - Remove the old copies from `3rd_party` (projects in the solution, include and library paths). vcpkg adds `vcpkg_installed\<triplet>\include` and links every installed `.lib` itself.
   - Includes: `<lua.hpp>`, `<ode/ode.h>`, `"ode/src/joint.h"`, `<sqfs/super.h>`, `<DirectXTex.h>`, `<nvsdk_ngx.h>`, `<FidelityFX/host/ffx_fsr3.h>`.
   - Keep the defines `dSINGLE`, `MSVC` (ODE) and `FFX_GCC` (FidelityFX).
   - Tracy: add `$(SolutionDir)vcpkg_installed\$(VcpkgTriplet)\include\ogsr-tracy` to the include path and compile `...\include\ogsr-tracy\TracyClient.cpp` in one project (xrCore, no precompiled header). See below.
   - Copy the DLSS runtime next to the exe in a post-build step: `$(SolutionDir)vcpkg_installed\$(VcpkgTriplet)\bin\nvngx_dlss.dll` (Release), `...\$(VcpkgTriplet)\debug\bin\nvngx_dlss.dll` (Debug).
   - Streamline: headers as `<streamline/sl.h>`; copy the folder `...\$(VcpkgTriplet)\bin\streamline` (Release, signed production DLLs) or `...\debug\bin\streamline` (Debug, development DLLs) next to the exe and load `streamline\sl.interposer.dll` by path after its signature check (no import library is installed).

## Why `ogsr-tracy` is sources only

`ogsr-tracy` installs Tracy's `public/` tree to `include\ogsr-tracy\` and builds nothing. The engine compiles `TracyClient.cpp` itself, as Tracy's manual recommends:

- All Tracy settings are defines (`TRACY_ENABLE`, `TRACY_ON_DEMAND`, `TRACY_NO_FRAME_IMAGE`, `TRACY_DBGHELP_LOCK=OgsrDbgHelp`), and the client and every file that includes `Tracy.hpp` must use the same ones. The engine builds two variants from one `vcpkg_installed`: the normal one and `BUILD_TRACE=1` with Tracy on. Only the engine's own compile of `TracyClient.cpp` follows the variant.
- Without `TRACY_ENABLE` the client compiles to a few thread-name helpers (`common/TracySystem.cpp`, about 13 KB of object code, no profiler, no thread, no socket) and every Tracy macro is empty. With it, it is the full client (about 900 KB).
- vcpkg's own `tracy` port builds a library with `TRACY_ENABLE` on, and the vcpkg MSBuild integration links every installed `.lib` into every build: a normal build could then start the profiler from that library's static initializers. Its options also don't cover `TRACY_NO_FRAME_IMAGE` or `TRACY_DBGHELP_LOCK`, and its version (0.13.1 at the engine's vcpkg baseline) doesn't match the viewer.
- The client must speak the protocol of `tracy-profiler.exe` / `tracy-capture.exe`, so the commit is pinned. A release tag has the tools as release binaries; a master commit has none, and the matching tools come from the `windows` artifact of upstream CI for that commit (`gh run download <run id> -R wolfpld/tracy -n windows`).
- `unused-variables.patch` adds `[[maybe_unused]]` to five variables that only `TRACY_ASSERT` reads. With `NDEBUG` the asserts are empty, and the engine builds with `/we4189`, so Release Tracy builds fail without it.

Private source repos (and this registry, if it is private) need git access without a prompt: Git Credential Manager or an SSH URL.
