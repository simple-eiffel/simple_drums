# Spike S6: GPU provider: RESULT (2026-11-27)

**Verdict: PASS.** NVIDIA's TensorRT for RTX plug-in runs our models on the RTX 5070 Ti under the
fleet's onnxruntime 1.32.0, with processor fallback disabled, matching the processor's output on
what we use, about 30 times faster.

## Setup
- Card: GeForce RTX 5070 Ti, compute capability 12.0, 16,303 MB, driver 621.14. Free memory at run
  time was only 2,392 MB (13,604 MB held by other programs); both models still ran.
- onnxruntime 1.32.0 (simple_onnx/lib/onnxruntime/bin, beside the exe), API 32.
- Plug-in: TensorRT-RTX-EP-ABI v0.5.0, `TensorRT-RTX-EP-ABI-v0.5.0-cu13.zip` from
  github.com/NVIDIA/TensorRT-RTX-EP-ABI releases, SHA-256 41469e0b…0aca3 (matches GitHub's digest),
  Apache-2.0. Holds `onnxruntime_providers_nv_tensorrt_rtx.dll` (exports CreateEpFactories,
  ReleaseEpFactory), `tensorrt_rtx_1_7.dll` (229 MB), `tensorrt_onnxparser_rtx_1_7.dll`,
  `tensorrt_plugins.dll`. Imports no CUDA runtime; needs only `nvml.dll` from the driver.
  NVIDIA's test matrix lists ORT 1.25.0-1.30.0 for v0.5; it loaded under 1.32.0 anyway.
- Models (pinned Hugging Face commits, MIT):
  - `musetric/beat-this-onnx` @25308706, beat_this.onnx, SHA-256 1337dc6c…b9e55
  - `StemSplitio/htdemucs-ft-drums-onnx` @55f929d3, htdemucs_ft_drums.onnx, SHA-256 f76b68af…cf27
- Input: fixed pseudo-random signal (same for both passes). Pass mark fixed before running: largest
  difference at most 1 percent of the processor output's peak, and the GPU's steady run faster.

## Results (logs/run2_per_stem.log, logs/run3_beat_this_pinned.log)
| Model | Processor steady | GPU steady | Speed-up | GPU first load (engine build) | Largest difference |
|---|---|---|---|---|---|
| Beat This! (1 window of 30 s) | 0.439 s | 0.014 s | 30.3x | 6.16 s | 0.0107 of peak 8.21 = 0.13 % |
| HT-Demucs drums (7.8 s segment) | 1.796 s | 0.061 s | 29.2x | 17.49 s | drums stem: 0.00044 of peak 0.345/0.364 = 0.13 % |

A 4-minute song is about 31 Demucs segments: about 2 seconds on the GPU against about 56 seconds on the processor.

## What it took
1. `SetDllDirectoryW (plug-in folder)` before `RegisterExecutionProviderLibrary`.
2. Every symbolic input dimension pinned with `AddFreeDimensionOverrideByName`, using the names in
   the graph: Beat This! has `windows` and `frames` (its card shows only `windows`). Without it the
   engine build fails: "kOPT values for profile 0 violate shape constraints" (logs/run1).
3. Parity judged on the output used. The Demucs drums specialist returns 4 stems; only drums is
   trained. Its untrained bass, other and vocals stems differ by up to 5.1 on the GPU. They are discarded.

## Consequences for the plan
- simple_onnx gets plug-in provider support (register, list devices, append V2, dimension overrides)
  on its own branch, with `ONNX_SESSION` reporting which provider ran.
- The plug-in is about 285 MB unpacked; download on first use, check its hash, keep it outside the repository.
- Engine builds cost 6-17 seconds per model on first load. TensorRT-RTX's runtime cache should make
  later loads faster (to measure).
- Linux: the same release ships `cu13-linux-x86_64`; to be checked under WSL. macOS has no NVIDIA
  card; it uses the processor or Core ML there.
