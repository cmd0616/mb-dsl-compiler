# Contributing

Thanks for contributing to `mb-dsl-compiler`. The goal is a “small but trustworthy” compiler frontend: the language stays intentionally compact, while every stage has explicit contracts, structured diagnostics, and verifiable output.

## Development environment

- MoonBit CLI (CI installs it with `hustcer/setup-moonbit@v1.27` on Windows and the official Unix install script on Linux/macOS)
- Bash (used by `scripts/verify-codegen.sh`)

## Required verification

Run the following after every change:

```bash
moon check
moon test
bash scripts/verify-codegen.sh
bash scripts/verify-version.sh
bash scripts/verify-lsp.sh
bash scripts/coverage.sh
moon bench --no-parallelize
python scripts/mutation_test.py
```

Acceptance criteria:

1. `moon check`: 0 errors and 0 warnings.
2. `moon test`: all tests pass, with no skipped or flaky tests.
3. Generated-code verification passes.
4. Version consistency and the LSP client integration session pass.
5. Coverage reports are generated and the mutation score is at least 80%.
6. README, architecture, language specification, and diagnostic-code documentation match the implementation.

## Developer Certificate of Origin (DCO)

Every commit must include a `Signed-off-by` line, confirming that you have the right to contribute the code and agree to the project license. Use `git commit -s` to add it automatically:

```text
Signed-off-by: Your Name <you@example.com>
```

Unsigned pull requests will not be merged. CI checks every commit for a sign-off.

## Change conventions

### Adding syntax

Update all of the following:

1. `token.mbt` / `tokenizer.mbt`
2. `ast.mbt`
3. `parser.mbt`
4. `checker.mbt` and `semantic.mbt`
5. `eval.mbt` / `eval_value.mbt`
6. `optimizer.mbt`
7. `formatter.mbt`
8. `codegen.mbt`
9. `visitor.mbt`
10. Corresponding tests and documentation

### Adding a diagnostic code

Update all of the following:

- `error_catalog.mbt`
- `docs/error-codes.md`
- `docs/language-spec-v1.md`
- Related tests

Diagnostic codes are a stable contract; do not change their meaning after release.

### Adding a builtin function

Update all of the following:

- `BuiltinTable`
- `builtin_arity()` and dispatch functions
- Parameter/result types in `semantic.mbt`
- Helper mappings in `codegen.mbt`
- End-to-end tests

## Testing style

- Put unit tests in topic-specific files, such as `semantic_test.mbt`.
- Put end-to-end tests in `compiler_test.mbt`.
- Randomized tests must use fixed seeds and must not be flaky.
- Property-test generators must stay within the valid DSL subspace.

## Commit messages

Recommended style:

```text
feat: add array literal support
fix: correct branch type diagnostic
docs: synchronize architecture with v0.9.1
test: add deterministic property tests
chore: unify module and CLI version
```

## Versioning and releases

- The module version lives in `moon.mod`.
- The shared product version lives in `version.mbt` and is used by the CLI, REPL, and LSP server.
- These versions must agree; `scripts/verify-version.sh` checks them.
- Release changes must be recorded in `CHANGELOG.md`.
