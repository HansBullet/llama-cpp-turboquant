# Run from an x64 Visual Studio developer PowerShell with CMake, Ninja,
# clang-cl and Vulkan SDK installed. No downloads or installation performed.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
foreach ($tool in @('cmake','ninja','clang-cl')) { Get-Command $tool -ErrorAction Stop | Out-Null }
if (-not $env:VULKAN_SDK) { throw 'VULKAN_SDK is not set' }
$build = Join-Path $root 'build-polaris-fx'
cmake -S $root -B $build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER=clang-cl -DCMAKE_CXX_COMPILER=clang-cl -DGGML_NATIVE=OFF -DGGML_AVX=ON -DGGML_AVX2=OFF -DGGML_AVX512=OFF -DGGML_AVX_VNNI=OFF -DGGML_CPU_ALL_VARIANTS=OFF -DGGML_VULKAN=ON -DGGML_CUDA=OFF -DGGML_HIP=OFF -DGGML_OPENCL=OFF -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF -DLLAMA_BUILD_TOOLS=ON -DLLAMA_BUILD_SERVER=ON -DLLAMA_BUILD_UI=OFF -DLLAMA_BUILD_APP=OFF -DLLAMA_OPENSSL=OFF
if ($LASTEXITCODE -ne 0) { throw 'Configure failed' }
cmake --build $build --target llama-server llama-cli llama-bench --parallel 4
if ($LASTEXITCODE -ne 0) { throw 'Build failed' }
Write-Host "Build complete: $build"
