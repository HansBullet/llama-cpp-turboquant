# Next steps

- Keep the existing b13558 installation as the fallback. Do not replace it based on a prefill win alone.
- Compare one model at a time with identical slot allocation, occupied prompts, requested layers, KV types and placement. Use actual loader allocation/offload information. Check per-run counts and numerical comparisons rather than relying on a successful launch.
- 8K and 16K completed twice per engine. Finish the 32K occupied-context matrix where memory and quality allow. Screen quantized K and V at 2K before investing in long runs. Reduced GPU layers at 32K are a distinct profile, not proof that 32K fits entirely in VRAM.
- Treat throughput on a short greedy or capped reasoning probe separately from quality or completed reasoning time. Confirm on a broader neutral evaluation corpus and longer natural workloads before changing defaults.
- Experiment with batch and microbatch sizes after identifying a memory-safe profile. Keep FA, cache format and thread count comparisons independently reversible.
- Defer persistent-memory integration until the operating profile and fallback are validated.
