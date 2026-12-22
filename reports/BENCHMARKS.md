# Benchmarks

## b13558 HTTP smoke (not a sustained benchmark)

Single resident 32,768-token slot; 64 uncached prompt IDs, 16 generated tokens, identical seed 42 and temperature zero. No competing model instance. Via `python scripts/polaris-fx-http-probe.py --tokens 64 --predict 16 --repeats 3`; client time to first visible text is not the model loader time.

| Run | Prompt t/s | Decode t/s | First visible (s) | Wall (s) |
|---|---:|---:|---:|---:|
|1|30.95|7.12|2.324|4.390|
|2|38.99|6.50|1.663|3.973|
|3|45.27|7.65|1.416|3.377|

Identical output SHA-256 `25a4701ad99661e392f50ad5346d3284d0ca626d5b35c945bf07d72d639d2a47`. Server reported `cache_n=0` for each run. No speedup, long-context stability or model accuracy claim follows from this smoke test. Windows reported a point-in-time dedicated allocation of 6,025 MiB and working set of 11,817 MiB for the baseline server. Loaded backends included Vulkan and piledriver CPU; neither the module list nor one allocation proves each intended layer was offloaded. Device snapshot is not a peak measurement.
