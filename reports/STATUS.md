# Polaris-FX status

The Windows Release server, CLI and benchmark build and run on FX-8350 and RX 570. The original b13558 files are intact. The hardware-specific compile profile and Vulkan WHT correction are separate, reversible commits.

With FP16 GPU KV at 2K and 4K, both builds actually offloaded 37/37 layers. The fork consistently improved input speed in matched 1,920- and 3,968-token tests, but generation rates overlap the regular build. With the original CPU-resident KV settings, the candidate was slower at generation. Do not set the candidate as the default on that evidence.

CPU quantization, Q6_K matrix multiplication, WHT, and a byte-exact Turbo3 Wave64 regression passed on this machine. At 8K (8,064 uncached input tokens), the fork processed prompts faster with similar decode. At 16K (16,256 input tokens, q8 K/V and FA enabled), b13558 processed prompts faster; the fork's small decode lead did not recover the extra prefill time. Both engines produced identical 64-token outputs at each matched depth. The 32K repetition and matched comparison were incomplete at this checkpoint; no 32K stability or winner claim. No model or hardware-specific private logs are part of the source tree.
