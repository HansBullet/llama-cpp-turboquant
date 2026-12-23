# Build only the Polaris-FX runtime and its numerical diagnostics.
# Run in an x64 VS developer shell. No installation or environment persistence.
[CmdletBinding()]
param([string]$VulkanSdk = $env:VULKAN_SDK, [ValidateRange(1,4)][int]$Jobs = 4)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$build = Join-Path $root 'build-polaris-fx'
# A copied VS tree can initialize successfully yet omit libcmt.lib and clang.
# Re-enter the registered developer shell in a child, never modifying the caller's PATH.
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
if (Test-Path -LiteralPath $vswhere) {
    $vs = & $vswhere -latest -products '*' -version '[17.0,18.0)' -requires Microsoft.VisualStudio.Component.VC.Llvm.Clang -property installationPath | Select-Object -First 1
    if ($vs) {
        $want = (Join-Path $vs 'VC').TrimEnd('\')
        $libok = @($env:LIB -split ';' | Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ 'libcmt.lib')) }).Count -gt 0
        if (-not $libok -or -not $env:VCINSTALLDIR -or $env:VCINSTALLDIR.TrimEnd('\') -ne $want) {
            if ($env:POLARIS_FX_BOOTSTRAP -eq '1') { throw 'Registered x64 toolchain did not initialize; check the C++ build tools installation.' }
            $save = @{}
            foreach ($key in 'POLARIS_FX_VCVARS','POLARIS_FX_SCRIPT','POLARIS_FX_BOOTSTRAP','POLARIS_FX_CLEAN','VULKAN_SDK') { $save[$key]=[Environment]::GetEnvironmentVariable($key,'Process') }
            try {
                $env:POLARIS_FX_VCVARS = Join-Path $vs 'VC\Auxiliary\Build\vcvars64.bat'
                $env:POLARIS_FX_SCRIPT = $PSCommandPath
                $env:POLARIS_FX_BOOTSTRAP = '1'
                if ($VulkanSdk) { $env:VULKAN_SDK = $VulkanSdk }
                $line = 'call "%POLARIS_FX_VCVARS%" && powershell.exe -NoProfile -File "%POLARIS_FX_SCRIPT%" -Jobs ' + $Jobs
                if ($env:VSCMD_VER -and $env:VCINSTALLDIR) {
                    $clean = Join-Path (Split-Path -Parent $env:VCINSTALLDIR.TrimEnd('\')) 'Common7\Tools\VsDevCmd.bat'
                    if (-not (Test-Path -LiteralPath $clean -PathType Leaf)) { throw 'Open a fresh PowerShell to avoid mixing developer environments.' }
                    $env:POLARIS_FX_CLEAN = $clean
                    $line = 'call "%POLARIS_FX_CLEAN%" -clean_env >nul && ' + $line
                }
                & $env:ComSpec /d /s /c $line
                if ($LASTEXITCODE -ne 0) { throw 'Build failed in the registered Visual Studio developer environment.' }
                return
            } finally {
                foreach ($key in $save.Keys) { [Environment]::SetEnvironmentVariable($key,$save[$key],'Process') }
            }
        }
    }
}
if (-not $env:VCINSTALLDIR) { throw 'Initialize the registered x64 Visual Studio environment (vcvars64.bat) first.' }
$clang = Join-Path $env:VCINSTALLDIR 'Tools\Llvm\x64\bin\clang-cl.exe'
if (-not (Test-Path -LiteralPath $clang -PathType Leaf)) { $clang = (Get-Command clang-cl.exe -ErrorAction Stop).Source }
if (-not $VulkanSdk) {
    $toolRoot = Split-Path -Parent (Split-Path -Parent ($env:VCINSTALLDIR.TrimEnd('\')))
    $choices = @((Join-Path $env:SystemDrive 'VulkanSDK'), (Join-Path $toolRoot 'VulkanSDK'), (Join-Path ([IO.Path]::GetPathRoot($env:VCINSTALLDIR)) 'DevTools\VulkanSDK'))
    $roots = @($choices | Select-Object -Unique | Where-Object {Test-Path -LiteralPath $_} | ForEach-Object {Get-ChildItem -LiteralPath $_ -Directory} | Where-Object {Test-Path -LiteralPath (Join-Path $_.FullName 'Bin\glslc.exe')})
    if ($roots.Count -eq 1) { $VulkanSdk = $roots[0].FullName }
}
if (-not $VulkanSdk) { throw 'Pass -VulkanSdk <SDK root> or set VULKAN_SDK.' }
foreach ($file in 'Bin\glslc.exe','Include\vulkan\vulkan_core.h','Lib\vulkan-1.lib') {
    if (-not (Test-Path -LiteralPath (Join-Path $VulkanSdk $file))) { throw "Incomplete Vulkan SDK: missing $file" }
}
$oldTemp = $env:TEMP
$oldTmp = $env:TMP
$oldSdk = $env:VULKAN_SDK
$oldParallel = $env:CMAKE_BUILD_PARALLEL_LEVEL
$oldShader = $env:GGML_VK_SERIAL_SHADER_VARIANTS
try {
    $tempDir = Join-Path $build 'tmp'
    $null = [IO.Directory]::CreateDirectory($tempDir)
    $env:TEMP = $tempDir
    $env:TMP = $tempDir
    $env:VULKAN_SDK = (Resolve-Path -LiteralPath $VulkanSdk).Path
    # Ninja owns outer parallelism. Each shader helper gets one glslc at a time.
    $env:CMAKE_BUILD_PARALLEL_LEVEL = '1'
    $env:GGML_VK_SERIAL_SHADER_VARIANTS = '1'
    $cmake = (Get-Command cmake.exe -ErrorAction Stop).Source
    $ninja = (Get-Command ninja.exe -ErrorAction Stop).Source
    # Keep the resident reference model usable on a 24 GB shared workstation.
    $physical = Get-CimInstance Win32_OperatingSystem -Property FreePhysicalMemory -ErrorAction SilentlyContinue
    if ($physical -and $physical.FreePhysicalMemory -lt 6*1024*1024 -and $Jobs -gt 2) {
        $Jobs = 2
        Write-Host 'Less than 6 GiB RAM available; lowering compiler concurrency to two.'
    }
    $cfg = @('-S',$root,'-B',$build,'-G','Ninja',"-DCMAKE_MAKE_PROGRAM=$ninja",
        '-DCMAKE_BUILD_TYPE=Release','-DCMAKE_EXPORT_COMPILE_COMMANDS=ON',
        "-DCMAKE_C_COMPILER=$clang","-DCMAKE_CXX_COMPILER=$clang",
        '-DGGML_CPU_PILEDRIVER_CLANGCL=ON','-DGGML_NATIVE=OFF','-DGGML_CPU_ALL_VARIANTS=OFF',
        '-DGGML_AVX=ON','-DGGML_AVX2=OFF','-DGGML_BMI2=OFF','-DGGML_AVX512=OFF','-DGGML_AVX_VNNI=OFF',
        '-DGGML_VULKAN=ON','-DGGML_CUDA=OFF','-DGGML_HIP=OFF','-DGGML_OPENCL=OFF',
        '-DGGML_BACKEND_DL=OFF','-DGGML_BLAS=OFF','-DGGML_RPC=OFF',
        '-DLLAMA_BUILD_TESTS=ON','-DLLAMA_BUILD_EXAMPLES=OFF','-DLLAMA_BUILD_TOOLS=ON',
        '-DLLAMA_BUILD_SERVER=ON','-DLLAMA_BUILD_UI=OFF','-DLLAMA_BUILD_APP=OFF','-DLLAMA_OPENSSL=OFF')
    & $cmake @cfg
    if ($LASTEXITCODE -ne 0) { throw 'CMake configuration failed.' }
    & $cmake --build $build --parallel $Jobs --target llama-server llama-cli llama-bench test-quantize-fns test-backend-ops test-polaris-wht-support test-polaris-wave64-bytes
    if ($LASTEXITCODE -ne 0) { throw 'Compilation failed.' }
    Write-Host "Build complete: $build"
} finally {
    $env:GGML_VK_SERIAL_SHADER_VARIANTS = $oldShader
    $env:CMAKE_BUILD_PARALLEL_LEVEL = $oldParallel
    $env:VULKAN_SDK = $oldSdk
    $env:TEMP = $oldTemp
    $env:TMP = $oldTmp
}
