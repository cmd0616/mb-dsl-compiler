# Changelog

All notable changes to `mb-dsl-compiler` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project follows semantic versioning.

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
