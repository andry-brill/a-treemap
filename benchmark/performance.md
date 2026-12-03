# Performance policy

`benchmark/layout_benchmark.dart` measures the pure engine independently of
Flutter frame scheduling. It reports p50, p95, and resident-memory delta for
separate preparation and reused-tree layout for 100/1,000/10,000 nodes, a 1,000-node resize sequence, focused zoom,
a 1,000-level hierarchy, and 30-frame keyed animated updates.

Layout, resize and focus runs share prepared immutable trees. Preparation includes validation, indexes, normalized branch totals and global color extrema.

Run locally from the repository root:

```console
dart run benchmark/layout_benchmark.dart
dart run benchmark/layout_benchmark.dart --verify
```

The verification budgets are deliberately portable release guards rather than
claims about a particular device:

| Scenario | p95 budget |
|---|---:|
| 100/1,000/10,000-node preparation | 50/250/2,500 ms |
| 100-node layout | 50 ms |
| 1,000-node layout | 250 ms |
| 10,000-node layout | 2,500 ms |
| 1,000-node resize | 300 ms |
| focused zoom | 100 ms |
| 1,000-level hierarchy | 500 ms |
| 30-frame 1,000-node transition | 1,500 ms |

Every scenario also has a 256 MiB resident-memory-delta ceiling. Track tighter
product-specific frame budgets on controlled hardware; shared CI runners are
used only to detect major algorithmic regressions.

## Engine measurements on Windows

The quick CI check uses short runs and measures the change in resident memory between the start and end of each scenario. For a baseline, `--baseline` runs each scenario in a fresh process with ten warmups and fifty measured iterations. The JSON output includes raw timings, p50, p95 and peak resident memory. Timings exclude fixture construction. Peak memory includes the SDK runtime, fixture construction and warmups.

Run these commands from the package root in PowerShell 7 to generate JIT, native AOT and per-item geometry results. Git ignores the output directory, `benchmark/results/`.

```powershell
New-Item -ItemType Directory -Force -Path build, benchmark/results | Out-Null
dart run benchmark/layout_benchmark.dart --baseline > benchmark/results/jit.json
dart compile exe benchmark/layout_benchmark.dart -o build/treemap-benchmark.exe
./build/treemap-benchmark.exe --baseline > benchmark/results/aot.json
./build/treemap-benchmark.exe --baseline --quality > benchmark/results/quality.json
```

The raw squarified stage runs the strategy on prebuilt siblings. The engine layout stage also includes node decisions, geometry materialization and the engine’s validation. The validation stages reuse a committed snapshot. The interpolation workload produces thirty frames per iteration. The separate quality file records every source item's area-share error, aspect ratio, and center movement with unchanged inputs and changed weights. All quality fixtures use zero spacing.

## Chrome profile

The benchmark-only Flutter entry point renders 1,000 leaves across ten groups and enables semantics. It measures presentation projection with a separate 1,000-level chain. The runner uses Node 22 or later with built-in WebSocket support. It launches the installed Windows Chrome in a fresh profile. Set `CHROME_EXECUTABLE` to use a specific Chrome executable. Flutter web performance events are available in profile builds. [Flutter web profiling](https://docs.flutter.dev/perf/web-performance)

```powershell
Push-Location example
flutter build web --profile --no-web-resources-cdn --no-wasm-dry-run -t benchmark/frame_profile.dart -o build/profile
Pop-Location
node benchmark/chrome_profile.mjs example/build/profile benchmark/results/chrome
```

Both label implementations receive the same sequence of sixty pointer movements, viewport resize, drill-down, reset and weight update. The runner requests 60 Hz for the benchmark Chrome process. To detect a different refresh mode, it checks the median of 120 idle intervals against the requested 16.67 ms period with 10% tolerance for Windows timer pacing. The report records that median and counts interaction intervals more than 0.5 ms above it. [Chromium's Windows vsync setting](https://chromium.googlesource.com/chromium/src/+/refs/heads/main/ui/gl/gl_switches.h)

The runner writes `frames.json` and `trace.json.gz` to `benchmark/results/chrome/`. Decompress the trace and open it in Chrome DevTools Performance to inspect individual long intervals and their action markers.
