# Benchmarks

This project provides two levels of performance observation: **in-process native microbenchmarks** (`bench.mbt`) and **coarse-grained CLI baselines** (end-to-end process startup to output). The former tracks algorithm-level regressions; the latter observes user-perceived latency.

## Native microbenchmarks

`bench.mbt` uses MoonBit's `@bench.T` test blocks. In release mode, the framework determines iteration counts and reports mean, standard deviation, and range:

```bash
moon bench --no-parallelize
```

There are currently five cases:

| Case | Observation target | Local reference (native/release) |
|---|---|---|
| `bench: tokenize + parse small program` | Lexing and recursive-descent parsing | approx. 3.93 µs |
| `bench: full compile small program` | Parse → check → evaluate → code generation | approx. 16.02 µs |
| `bench: lint generic function` | Semantic checking of a generic function | approx. 15.66 µs |
| `bench: semantic tokens generation` | Full semantic token encoding | approx. 19.00 µs |
| `bench: json rpc round trip` | JSON-RPC request parsing and response construction | approx. 1.90 µs |

The data comes from a local Windows / native release environment and is only a trend baseline. CI runs on different runners, so values vary; no hard performance gate is enforced.

## Regression baseline

The `v0.9.1` baseline is `native-windows-v0.9.1`, collected with `moon bench --no-parallelize` on Windows / native release. Compare results on the same platform with the same command:

- **Green**: mean is unchanged or within 20% of the baseline.
- **Yellow**: increase of 20% to 50%; explain the cause in the PR and check repeated runs to distinguish noise.
- **Red**: increase of more than 50%, or more than 2× the baseline on a non-matching platform; requires a performance review.

CI runs the same benchmarks on Ubuntu and archives the output as `benchmark-report` for long-term trend tracking. Because runner hardware differs, cross-platform absolute values are not used as a hard gate.

## Coarse-grained CLI baseline

In Windows / PowerShell, run the same expression 20 times with `moon run cmd/main -- eval ... --json`:

```powershell
$sw = [Diagnostics.Stopwatch]::StartNew()
1..20 | ForEach-Object {
  moon run cmd/main -- eval "1 + 2 * 3" --json | Out-Null
}
$sw.Stop()
$sw.Elapsed.TotalMilliseconds
```

| Scenario | 20 runs | Mean per run | Notes |
|---|---:|---:|---|
| `1 + 2 * 3` | approx. 2232 ms | approx. 112 ms | Simple arithmetic expression |
| `sum_array([1, 2, 3])` | approx. 2140 ms | approx. 107 ms | Array literal and builtin function |

These numbers include process startup, runtime initialization, CLI argument parsing, the full compilation pipeline, and JSON output. They reflect user-perceived latency rather than pure algorithm performance.

## Interpretation

- Native benchmarks keep the compile core in the microsecond range and are suitable as a regression baseline and optimization check.
- Most CLI baseline cost comes from process startup and the `moon run` wrapper.
- Microbenchmarks use `b.keep(...)` so results are not optimized away.

## Future work

- Add separate microbenchmarks for compilation stages (lexing / parsing / semantic analysis / optimization / evaluation / generation).
