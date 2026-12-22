# Build record

Base commit: `11765ffec`, `polaris-fx`. Windows x64, FX-8350, RX 570 (8 GB), 24 GB DDR3. The copied VS toolchain initialized but selected MSVC 14.42 with no VC library directory on LIB; an independent probe failed to link LIBCMT.lib. Registered VS2022 Build Tools (17.14) provided working MSVC 14.44.35207, CMake, Ninja and the Windows SDK 10.0.22621.0. The official core x64 Vulkan SDK 1.4.370.0 installed in copy-only mode. Verified SHA-256 `05b984f7279c82b5e4cee9db326ade1f759230fa07a37f5f1f486f158f3a4102`, valid LunarG Authenticode signature, headers, import library, SPIRV-Headers CMake config, executable glslc and spirv-val. No driver replacement.

Runtime CPUID: SSSE3/SSE4.1/SSE4.2/AVX/FMA3/F16C present; OSXSAVE and XCR0 XMM+YMM enabled; AVX2 and BMI2 absent.
