# Changelog

All notable changes to `mb-dsl-compiler` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project follows semantic versioning.

## [Unreleased]

### Added

- `E040 DUPLICATE_SYMBOL` diagnostic for symbols defined in more than one reachable module.
- `RequestId` now distinguishes explicit `id: null` from notifications and rejects invalid JSON-RPC request ids.

### Changed

- All user-facing Markdown documentation is now written in English.
- The README introduction no longer includes a separate technical-depth section; detailed implementation notes remain in `docs/architecture.md`.
- `merge_program` now merges only modules reachable from the entry module, detects duplicate symbols across them, and builds per-module source maps so dependency diagnostics report the correct source file.
- REPL and LSP type queries now share the semantic layer's unified type lookup instead of maintaining a separate inference path.
- LSP enforces the initialize/shutdown lifecycle and reports exact diagnostic token ranges.
- `ValueEnv` and `FunctionTable` snapshots make REPL evaluation transactional: a failing multi-statement line rolls back all bindings and functions.
- The optimizer preserves literal types during folding and only reports `optimized` when the AST actually changes.
- `DiagnosticCode` catalog is generated from the enum, and structured code-action hints replace message-text parsing.
- Code generation now reads builtin result categories and helper names from `builtin.mbt` instead of hardcoding builtin names, leaving `builtin.mbt` as the single source of truth.

### Fixed

- CLI JSON output is now constructed as structured JSON instead of string concatenation, avoiding escaping errors.
- Optimizer no longer treats `BoolLit` or comparison results as integers during constant folding.
- Diagnostics from dependency modules no longer report column/line offsets of the entry module.
- Multi-file semantic diagnostics now use offsets relative to their own source file, so line/column rendering stays correct for the entry module as well as dependencies.

## [0.9.1] - 2026-12-17

### Changed

- Product name and version now come from `version.mbt`; `scripts/verify-version.sh` validates them against `moon.mod` in CI and Release workflows.
- Production diagnostic emission now uses `DiagnosticCode` constructors instead of duplicated string literals, and the catalog renderer is generated from the enum.
- Builtin parameter/result categories and codegen helper names are centralized in `builtin.mbt`; LSP completion candidates now come from `BuiltinTable`.
- Mutation testing samples every operator per target file instead of only the first operator; the broader suite reports 19 mutants with a 100% score.
- CI and Release scripts no longer contain local MoonBit installation paths; callers provide the `MOON` executable when it is not on `PATH`.
- Documentation, templates, and benchmark baseline references synchronized with `v0.9.1`.

### Fixed

- Parser syntax errors no longer reuse `E018 CALL_ARITY_MISMATCH`; missing delimiters now use `E003`, `E012`, or `E023`.
- `textDocument/publishDiagnostics` includes a structured `data.suggestedSymbol` hint, so code actions no longer infer symbol names from human-readable messages.
- Mutation script no longer lets one operator occupy all samples for a file.
- Version literals in CLI, REPL, LSP, and LSP verification script replaced with shared/dynamic values.

### Added

- Boundary tests for semantic type unknown-check, semantic report out-of-range access, module graph out-of-range access, declaration lookup with wrong keyword, and standards-compliant diagnostic ranges.
- `scripts/verify-version.sh` for release-blocking version consistency checks.

## [0.9.0] - 2026-12-16

### Added

- **Module visibility enforcement**: cross-module references now require importing the defining module and marking the declaration `pub`; new stable diagnostic `E039 INVISIBLE_NAME`.
- **LSP advanced capabilities**: `textDocument/semanticTokens/full` (8-type legend), `textDocument/signatureHelp` (user and builtin signatures with active parameter), and `textDocument/codeAction` (quick fixes for `E001`, `E017`, `W001`).
- **Quality infrastructure**: coverage script with summary/HTML reports, five native `moon bench` benchmarks with a documented regression baseline, and a mutation-testing script with an 80% CI threshold (current score 100%).
- **Release automation**: tag-triggered workflow creates GitHub Releases with SHA-256 source checksums; multi-platform CI matrix across Ubuntu, Windows and macOS.
- **Project governance**: issue/PR templates, CODEOWNERS, DCO sign-off check, contributing guide and checksum generation.
- `DiagnosticCode::all()` for exhaustive catalog validation.

### Changed

- User-defined functions now take precedence over same-named builtins; generic call sites specialize result types from actual arguments.
- LSP symbol locations use declaration-pattern matching; completion after `x.` returns only struct fields.
- Test assertions tightened (exact definition ranges and standards-compliant diagnostic ranges); 125 tests passing.
- LSP verification upgraded from a streaming smoke test to a long-lived client integration session with request-id matching, document changes, semantic tokens, signature help, and diagnostics-driven code actions.
- Module, CLI, REPL and LSP serverInfo versions unified at `0.9.0`.

### Fixed

- `textDocument/publishDiagnostics` now emits a standard LSP `range` object with `start` and `end`; this also restores diagnostics-driven code actions in real clients.
- CI now uses `hustcer/setup-moonbit@v1.27`, which fixes the Windows archive/update path used by the previous version.

### Known limitations

- LSP symbol resolution remains current-document only (no cross-file indexing).
- Editors must launch the compiled `lsp` binary, not `moon run cmd/lsp`.

## [0.8.1] - 2026-12-16

### Fixed

- **LSP deadlock**: replaced `read_all()` batch input with true streaming frame reading (`read_until` + `read_exactly`), responding immediately per frame. The server now works with real editor long-lived connections instead of requiring EOF.
- Documented that editor integrations must use the compiled binary, not the `moon run` wrapper (which does not forward stdin frame-by-frame).
- LSP smoke test rewritten to exercise streaming (multiple frames written with stdin open) and to assert dynamic completion and real definition.

### Added

- `lsp_symbols.mbt`: static symbol table extracted from AST — variable/function/struct/field declarations with positions and detail strings.
- Dynamic completion now includes document symbols (variables, functions with signatures, structs, fields) in addition to keywords and builtins.
- Real `textDocument/definition`: resolves the identifier under the cursor to its declaration location in the current document; returns `null` when unresolved.
- `SymbolKind::kind_name()` for stable kind naming.

### Changed

- Module, CLI and LSP serverInfo versions unified at `0.8.1`.

### Known limitations

- Document sync uses full-text mode; symbol resolution is current-document only (no cross-file / cross-module).
- Editors must launch the compiled `lsp` binary, not `moon run cmd/lsp`.

## [0.8.0] - 2026-12-15

### Added

- Language Server Protocol support over stdio (`cmd/lsp`), built on JSON-RPC 2.0.
- `jsonrpc.mbt`: request parsing, response/notification construction, standard error codes (-32700/-32600/-32601/-32602/-32603), Content-Length frame parsing and UTF-8 byte-length accounting.
- `lsp.mbt`: server state machine with lifecycle (`initialize`/`shutdown`/`exit`), document sync (`didOpen`/`didChange`/`didClose`), `publishDiagnostics`, `textDocument/hover`, `textDocument/completion` and `textDocument/definition`.
- Hover type inference reusing REPL session evaluation over the document context.
- Completion candidates covering keywords, builtin types and builtin functions.
- Comprehensive LSP test suite (`lsp_test.mbt`) with 12 tests covering protocol, frames, lifecycle, diagnostics, document sync, hover, completion, definition and UTF-8 handling.
- LSP documentation under `docs/lsp.md`.

### Changed

- Module and CLI versions are unified at `0.8.0`.

### Known limitations

- Document sync uses full-text mode (`textDocumentSync: 2`); incremental range edits are not implemented.
- Definition jumping returns a placeholder location; full symbol resolution is not implemented.
- Completion candidates are a static set; custom symbols from the current session are not included.

## [0.7.0] - 2026-12-15

### Added

- User-defined generic functions: `fn name[T, U](params) -> T = expr` with one or more type parameters.
- Type variables across the pipeline: `TypeAnn::TVar`, `SemanticType::SVar`, `FunctionDef::type_params`.
- Generic function code generation to MoonBit `fn[T, U] name(...)`.
- Type-variable compatibility: `SVar` is compatible with any type in both dynamic and strict checking.
- Diagnostic `E038` for invalid generic type parameter syntax.
- Generic function support in formatter, optimizer, checker, function table and REPL.
- Generated-code verification for generic functions.

### Changed

- `FunctionDef::generic()` and `Stmt::function_generic()` added; existing constructors remain compatible (empty type parameters).
- Module and CLI versions are unified at `0.7.0`.

### Known limitations

- Generic return annotations are checked loosely: a type variable is compatible with any declared return type at definition time; call-site specialization is not yet performed.
- Functions named after builtins (e.g. `first`) are still shadowed by builtin dispatch.

## [0.6.0] - 2026-12-15

### Added

- User-defined `struct` types: declarations (`struct Name { field: T, ... }`), construction (`Name { field: expr }`) and field access (`value.field`).
- Named type annotations (`TNamed` / `SNamed`) resolved against declared structs, with unknown-type and unknown-field diagnostics.
- Runtime struct values (`Value::StructVal`) with field lookup, equality and text rendering.
- Struct code generation to MoonBit `struct` definitions, struct literals and field access.
- Struct support in formatter, visitor, optimizer, checker, function analysis and REPL session.
- Diagnostics `E034`-`E037` for struct syntax, unknown struct, unknown field and invalid field access.
- Generated-code verification for struct definitions and field access.

### Changed

- Parser pre-scans struct declarations so named annotations resolve only to declared types; unknown names still report `E020`.
- Module and CLI versions are unified at `0.6.0`.

## [0.5.0] - 2026-12-14

### Added

- Interactive REPL with persistent variable bindings and function definitions across lines.
- `ReplSession` / `ReplOutcome` APIs backed by long-lived `ValueEnv` and `FunctionTable`.
- REPL commands: `:help`, `:quit`, `:clear`, `:env`, `:type <expr>`.
- `repl` CLI command with line-oriented stdin loop and UTF-8 BOM tolerance.
- `parse_repl_command()`, `render_repl_outcome()`, `render_repl_env()` and `ReplSession::type_of_source()`.
- Public `validate_tokens()` reused by both compile and REPL pipelines.

### Changed

- Failed REPL inputs no longer mutate session state.
- Module and CLI versions are unified at `0.5.0`.

## [0.4.0] - 2026-12-14

### Added

- Module system with `module`, `import` and `pub` declarations across multiple source files.
- `Program` AST layer carrying module name, imports and public exports without breaking existing `Stmt` APIs.
- `ModuleGraph` with duplicate-module checks, unknown-import checks, cycle detection and dependency-first topological ordering.
- `build_project()` for merging multiple modules into one `Program` and compiling with the unified pipeline.
- Diagnostics `E025`-`E027` and `E030`-`E033` for module syntax and graph errors, with file-origin metadata.
- `build` CLI command that scans a directory for `.dsl` / `.mbt` sources and accepts an optional entry module.
- File-aware diagnostics and `parse_program()` / `compile_program()` APIs.
- Module example under `examples/modules/`.

### Changed

- `Diagnostic` carries an optional source file; existing constructors remain compatible.
- `compile()` is now built on top of `compile_program()`.
- Module and CLI versions are unified at `0.4.0`.

## [0.3.0] - 2026-12-14

### Added

- Recursive `Array[T]` type annotations, including nested arrays and empty-array inference.
- Function return type annotations with syntax `fn name(params) -> T = expr`.
- Diagnostic `E024` for return annotation mismatches.
- Generic MoonBit helper functions for `len`, `first` and `last` in generated code.
- Generated-code verification for `Array[String]` and return annotations.

### Changed

- `SemanticType` and `TypeAnn` now carry array element types.
- Explicit annotations use strict compatibility: `Unknown` no longer silently matches any declared type.
- `first` / `last` infer their result from the array element type.
- Function signatures carry declared return types for forward references.
- Module and CLI versions are unified at `0.3.0`.

## [0.2.0] - 2026-12-14

### Added

- Productized CLI with `eval`, `check`, `codegen`, `format`, `help`, `version`, JSON/text output and semantic exit codes.
- Stable diagnostic catalog, source locations, line/column rendering and source-context diagnostics.
- Parser error recovery with `E010`-`E016` and synchronized statement restart.
- Semantic type rules, division-by-zero checks, Bool-branch checks and typed evaluation.
- Bool, string and array literals, including escape sequences.
- Function definitions, typed parameters, user-function calls and builtin dispatch.
- Array builtins: `sum_array`, `len`, `first`, `last`.
- Type annotations for `let` and function parameters.
- Diagnostics `E017`-`E023` for calls, annotations and array syntax.
- Composable optimization passes: constant folding and dead-let elimination.
- Reproducible generated-code compile verification via `scripts/verify-codegen.sh`.
- Deterministic property tests for random arithmetic, arrays and bindings.
- Engineering docs: `docs/test-matrix.md`, `docs/benchmarks.md`, `CONTRIBUTING.md`.

### Changed

- `compile()` now runs semantic checks, merges structured diagnostics and uses a typed evaluator with a function table.
- Codegen emits only used builtin helpers and generates compilable MoonBit source.
- Documentation was synchronized with the current implementation.
- Module version and CLI version are unified at `0.2.0`.

## [0.1.0]

### Added

- Initial lexer, recursive-descent parser, AST, checker, evaluator, optimizer, formatter, visitor and code generator.
- Basic `compile()` pipeline and end-to-end tests.
