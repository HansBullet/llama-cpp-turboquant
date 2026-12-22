# Next steps

1. Verify installed LLVM, compiler feature macros, all production targets and numerical diagnostics on actual hardware.
2. Test CPU quantization/vec_dot and Vulkan numerical fixtures before enabling any experimental KV format.
3. Compare baseline vs candidate serially with identical token IDs. Distinguish configured allocation from occupied context; warm up, record raw samples and measure real prompt evaluation, cache hits and truncation. Preserve and restore the existing server settings when exclusive GPU measurement is needed.
4. Keep the memory-system project out of scope until a verified inference baseline exists.
