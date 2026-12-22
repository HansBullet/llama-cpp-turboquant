# Findings

- Generic clang-cl `/arch:AVX` doesn't independently select FMA3 and F16C in this branch's MSVC CMake path. Set these only for the opted-in CPU target, and explicitly turn BMI2 off. The normal no-native configuration could otherwise inherit BMI2 on.
- Ninja's outer job limit alone does not cap shader-generator child compilers. A single child slot per generator lets the outer Ninja build schedule own the four-job budget.
- Wave64: the current subgroup-selection fallback should not receive the old patch a second time. The medium tile guard in the branch does not imply a performance win for this model. A TurboQuant shader path needs actual GPU KV tensors; CPU KV, f16, FA-off is the control, not evidence for TurboQuant support.
- Verify GPU versus CPU TURBO_WHT when an explicit 32/64 group width or scale tensor is present. Static inspection suggests the current Vulkan kernel implements only width 128, unscaled; neither short HTTP generations nor a tolerance-only TQ test validate that path.
