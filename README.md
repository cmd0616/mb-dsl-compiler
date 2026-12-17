# mb-dsl-compiler

Current version: `0.9.1`

**A small expression DSL compiler for MoonBit** with a complete frontend pipeline: lexing → recursive-descent parsing → AST → static checking → interpretation / code generation.

## Quick start

```bash
moon check
moon test
moon run cmd/main -- --help
moon run cmd/main -- eval "1 + 2 * 3" --json
moon run cmd/main -- eval "max(3, 9)"
moon run cmd/main -- eval "fn double(x) = x * 2; double(21)"
moon run cmd/main -- eval "sum_array([1, 2, 3])"
moon run cmd/main -- eval "let x : Int = 2 + 3; x"
moon run cmd/main -- eval "let xs : Array[String] = [\"a\", \"b\"]; first(xs)"
moon run cmd/main -- eval "fn add(x : Int, y : Int) -> Int = x + y; add(2, 3)"
moon run cmd/main -- codegen "let x = 2 + 3; x * 2"
moon run cmd/main -- format "let x=1+2;x"
moon run cmd/main -- build ./examples/modules main
moon run cmd/main -- repl
moon build && ./_build/native/debug/build/cmd/lsp/lsp   # Start the language server (stdio; editors use the binary)
```

`cmd/main` is a runnable CLI supporting `eval`, `check`, `codegen`, `format`, `build`, `repl`, `help`, and `version`. It supports both text and JSON output and uses semantic exit codes: `0` for success, `1` for compilation errors, and `2` for argument errors. `build` scans `.dsl` / `.mbt` files, merges them in module dependency order, and uses `main` as the default entry module. `repl` starts an interactive session where variables and functions persist across lines. `cmd/lsp` is a language server with frame-by-frame streaming responses, dynamic symbol completion, real definition navigation, semantic tokens, signature help, and code actions. Editors must launch the compiled binary; see [docs/lsp.md](docs/lsp.md).

## Why this project

The MoonBit ecosystem lacks a lightweight, embeddable example of an expression DSL compiler. This project implements a compiler frontend from scratch and shows how a source string passes through a complete pipeline to become an executable result or generated code.

## Core modules

| Module | Responsibility |
|---|---|
| `token` | Token definitions: `TokenKind` and `Token` |
| `tokenizer` | Lexing: source text → token stream |
| `ast` | AST types: `Expr` / `Stmt` / `TypeAnn` / `Param` / `Program`, including `Array[T]`, return annotations, and module metadata |
| `parser` | Recursive-descent parsing with `Array[T]`, return annotations, `module` / `import` / `pub`, structs, generics, and error recovery; legacy APIs remain compatible |
| `module` | Module system: source parsing, module graph, dependency checks, cycle detection, topological ordering, cross-module visibility enforcement, and multi-file merging |
| `checker` | Legacy compatibility checks: zero literals and division hints |
| `semantic` | Semantic type checking: Int/Bool/String/Array[T] rules, strict annotation compatibility, array element consistency, and function signatures |
| `source_map` | Mapping from statement indexes to source positions |
| `diagnostic` | Structured diagnostics: `Severity` / `Diagnostic` / `DiagnosticBag`; `from_report()` preserves severity |
| `value` | Typed runtime values: `Int` / `Bool` / `Array` / `String` |
| `eval` | Legacy integer interpreter backed by `Map[String, Int]` |
| `eval_value` | Main typed evaluator, including diagnostic-aware evaluation, arrays, builtins, user functions, and recursion depth protection |
| `builtin` | Builtin function table and dispatch for math, string, array, and conversion functions, including `sum_array` |
| `function` | Function definition table, call-site collection, dependency validation, and compile-time registration |
| `optimizer` | Composable optimization passes: type-preserving constant folding, dead-binding elimination, and optimization statistics |
| `formatter` | AST → normalized source text, including strings and function syntax |
| `visitor` | AST traversal, statistics, variable collection, substitution, and call detection |
| `codegen` | Code generation: AST → compilable MoonBit source, with generic array helpers emitted on demand |
| `compiler` | Unified `compile()`, `compile_program()`, `build_project()`, configuration, results, and convenience APIs |
| `error_catalog` | Catalog of stable diagnostic codes and descriptions |
| `diagnostic_render` | Line/column locations, source snippets, and diagnostic rendering |
| `cli` | Command parsing, output formats, CLI execution status, and result rendering |
| `repl` | Interactive sessions: persistent variables/functions, line-by-line evaluation, command parsing, and result rendering |
| `jsonrpc` | JSON-RPC 2.0: request parsing, response construction, standard error codes, frame parsing, and UTF-8 byte length |
| `lsp` | Language server: lifecycle, document management, diagnostics, hover, dynamic completion, real definition navigation, semantic tokens, signature help, and code actions |
| `lsp_symbols` | Static symbol table: AST extraction of variable/function/struct/field positions and details |

## Documentation

- [Architecture](docs/architecture.md)
- [Language Specification v1](docs/language-spec-v1.md)
- [Diagnostic Code Catalog](docs/error-codes.md)
- [Test Matrix](docs/test-matrix.md)
- [Benchmarks](docs/benchmarks.md)
- [Contributing](CONTRIBUTING.md)
- [Changelog](CHANGELOG.md)

## Language syntax

```text
program    := [ "module" ident ";" ] [ "import" ident ";" ]* statement ( ";" statement )*
statement  := [ "pub" ] "let" ident [ ":" type ] "=" expression
           | [ "pub" ] "fn" ident [ "[" typeparams "]" ] "(" params ")" [ "->" type ] "=" expression
           | [ "pub" ] "struct" ident "{" fields "}"
           | expression
params     := ident [ ":" type ] ( "," ident [ ":" type ] )*
fields     := ident [ ":" type ] ( "," ident [ ":" type ] )*
typeparams := ident ( "," ident )*
type       := "Int" | "Bool" | "String" | "Array" | "Array[" type "]" | ident
postfix    := primary ( "." ident )*
primary    := ... | ident "{" ( ident ":" expression ( "," ident ":" expression )* )? "}"
expression := comparison
comparison := addition ( ( ">" | "<" ) addition )*
addition   := multiplication ( ( "+" | "-" ) multiplication )*
multiplication := atom ( ( "*" | "/" ) atom )*
atom       := number | bool | string | array | ident | ident "(" args ")"
           | "(" expression ")" | "if" expression "then" expression "else" expression
array      := "[" [ expression ( "," expression )* ] "]"
args       := expression ( "," expression )*
```

## Usage examples

### Unified compilation entry point

```moonbit
let result = compile("let x = 2 + 3", CompileConfig::default())
let value = result.value.to_text()          // "5"
let code = result.code                      // MoonBit source
let has_error = result.diagnostics.has_errors()
let optimized = result.optimized
```

`compile()` returns the evaluation result, generated code, structured diagnostics, and optimization status in one value. `quick_eval()`, `quick_codegen()`, `lint()`, and `source_complexity()` are convenience entry points built on the same pipeline.

### Arithmetic expression

```moonbit
let result = eval_source("1 + 2 * 3")  // 7
```

### Variable binding

```moonbit
let result = eval_source("let x = 5; x + 1")  // 6
```

### Conditional expression

```moonbit
let result = eval_source("if 1 > 0 then 10 else 20")  // 10
```

### Code generation

```moonbit
let code = generate_source("let x = 1 + 2")
// fn main() -> Unit {
//   let x = (1 + 2)
// }
```

## Verification

```powershell
bash scripts/verify-version.sh   # moon.mod and source versions agree
moon check                       # 0 errors, 0 warnings
moon test                        # 138 tests passed
bash scripts/verify-codegen.sh   # generated code compiles
bash scripts/verify-lsp.sh       # LSP client integration session
bash scripts/coverage.sh         # coverage summary + HTML report
moon bench --no-parallelize      # 5 native benchmarks
python scripts/mutation_test.py  # mutation score (currently 100%)
```

## License

This project is licensed under the Apache License, Version 2.0. See [LICENSE](LICENSE) for the full text.

See [NOTICE](NOTICE) for attribution and [THIRD-PARTY.md](THIRD-PARTY.md) for third-party code and resources.
