# Test Matrix

Current test count: **140**, all passing.

| Layer | Main files | Coverage |
|---|---|---|
| Lexing | `compiler_test.mbt`, `parser_recovery_test.mbt` | Numbers, identifiers, keywords, string escapes, array brackets, colons, token positions |
| Parsing | `parser_recovery_test.mbt`, `compiler_test.mbt` | Operator precedence, `if`, functions, type annotations, arrays, missing semicolons, unknown characters, parenthesis recovery, `module` / `import` / `pub` syntax and diagnostics |
| Diagnostics and rendering | `diagnostic_cli_test.mbt` | `DiagnosticCode`, catalog rendering, line/column locations, source context, compact diagnostics |
| Semantics | `semantic_test.mbt`, `compiler_test.mbt` | Type rules, division by zero, Bool conditions, branch consistency, `Array[T]` element types, strict annotation compatibility, return annotation checks |
| Evaluation | `compiler_test.mbt`, `semantic_test.mbt` | Int/Bool/String/Array, builtins, user functions, forward calls, recursion depth protection |
| Optimization | `compiler_test.mbt` | Constant folding, type-preserving folding, dead-binding elimination, custom pass configuration |
| Formatting | `compiler_test.mbt` | Default/compact modes, string escapes, arrays, functions, type annotations |
| Code generation | `compiler_test.mbt` | On-demand helpers, type annotations, array generation, builtin mappings |
| Module system | `compiler_test.mbt` | `Program` parsing, module graph, duplicate/unknown import/cycle diagnostics, topological sorting, module names derived from paths, multi-file merge compilation, entry-reachable dependency merging, duplicate symbol detection `E040`, dependency diagnostic file attribution, missing entry, cross-module visibility `E039`, exhaustive diagnostic-code catalog |
| Type system | `compiler_test.mbt` | struct declaration/construction/field access, generic functions and type variable compatibility, call-site return-type specialization, user functions taking precedence over builtins, type annotations, error diagnostics, codegen, formatting, value rendering, REPL persistence |
| LSP | `lsp_test.mbt`, `scripts/verify-lsp.sh` | JSON-RPC protocol, frame parsing, UTF-8 byte length, lifecycle, standard diagnostic ranges, document sync, hover, dynamic field completion, exact definition navigation, semantic tokens, signature help, code actions, request-id matching in a long-lived client session |
| REPL | `compiler_test.mbt` | Session persistence, failure isolation, command parsing, type queries, result rendering, BOM compatibility, `repl` CLI arguments |
| CLI | `diagnostic_cli_test.mbt`, `compiler_test.mbt` | Argument parsing, command mapping, JSON/text rendering, exit status, `build` argument parsing |
| Property tests | `property_test.mbt` | Deterministic random arithmetic, array length/sum, let-binding consistency |
| Generated-code compilation | `scripts/verify-codegen.sh` | Generated source covering `Array[String]`, return annotations, and generic helpers, verified with `moon check` |

## Verification commands

```bash
moon check
moon test
bash scripts/verify-codegen.sh
bash scripts/verify-lsp.sh
bash scripts/coverage.sh
moon bench --no-parallelize
python scripts/mutation_test.py
```

CI runs check/build/test and the end-to-end scripts on Ubuntu, Windows, and macOS. Coverage and benchmarks generate reports on Ubuntu, and mutation testing enforces an 80% score threshold (currently 100%).

## Coverage boundaries

The following capabilities are not yet covered by automated tests:

- Real backend artifacts (the project currently generates MoonBit source only).
- Incremental LSP document synchronization and cross-file symbol resolution (document sync is currently full, and symbol resolution is limited to the current document).
- Concurrent or incremental compilation (out of scope for this project).
