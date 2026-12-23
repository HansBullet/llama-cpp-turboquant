# Findings

- Generic clang-cl `/arch:AVX` doesn't independently select FMA3 and F16C in this branch's MSVC CMake path. Set these only for the opted-in CPU target, and explicitly turn BMI2 off. The normal no-native configuration could otherwise inherit BMI2 on.
- Ninja's outer job limit alone does not cap shader-generator child compilers. A single child slot per generator lets the outer Ninja build schedule own the four-job budget.
- Wave64: the current subgroup-selection fallback should not receive the old patch a second time. The medium tile guard in the branch does not imply a performance win for this model. A TurboQuant shader path needs actual GPU KV tensors; CPU KV, f16, FA-off is the control, not evidence for TurboQuant support.

## Hardware observations and numerical tests

The RX 570 reports Vulkan 1.3.260, an AMD proprietary driver, and minimum and maximum subgroup sizes both equal to 64. FP16 arithmetic is unavailable; 16-bit storage is supported. Packed 4x8 integer dot is not hardware accelerated. Do not infer acceleration just because an operation exists.

- test-quantize-fns exited 0, including Q6_K; the suite explicitly skips the rotated Turbo2/3/4/5/6 forms.
- Explicit CPU and Vulkan Q6_K x F32 MUL_MAT (16x1, K=256) ran two reference checks on each device, all passed.
- Standard 128-wide unscaled WHT forward, inverse and round-trip: 3/3 Vulkan checks passed.
- Small Vulkan SET_ROWS Turbo3, Turbo4, TQ4_1S: 3/3 passed. The TQ4_1S reference test alone is not sufficient for numerical acceptance.
- A unit-basis vector through the real Turbo3 SET_ROWS backend matched the analytical expected 32 packed quantization bytes and all 16 ballot/sign bytes on both CPU and RX 570. The FP16 norm was 1.322266 on both. This specifically distinguishes upper and lower wave64 halves; it does not validate all inputs or KV types.
- Separate capability regression: before the fix, the Vulkan backend advertised 12/16 width/scale/direction cases the shader cannot handle. The local change narrows the advertised Vulkan support to unscaled 128-element transforms and leaves unsupported configurations available on CPU.

## Implications for this workload

- At 2K and 4K GPU-resident FP16 KV, the loader placed 37/37 layers and 5,921.78 MiB of model buffers on the RX 570. The 2K GPU KV buffer was 288 MiB for FP16 K/V and 153 MiB for q8 K/V. The CPU-mapped model buffer was 486.86 MiB.
- A smaller cache is not automatically faster: at 1,920/64 with Flash Attention off, the single Q8-key/FP16-value run was 5.03 decode tokens/s; a Turbo3-key/FP16-value run reached 7.82, versus 11.68-12.51 for FP16. Keep FA and cache format explicit when comparing results.
- Both 2K and 4K GPU-KV input rates favored the fork in the measured runs. Generated-token rates overlap. Distinguish time spent reading the prompt from time spent writing the answer.
- The shorter-input prefill advantage did not generalize to 16K in the q8 K/V, FA-on profile: for 16,256 input tokens the fork needed roughly 415 s to first visible text vs 321 s for b13558. Different cache and context settings across depths prevent attribution to length alone.
