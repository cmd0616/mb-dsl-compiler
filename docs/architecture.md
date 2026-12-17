# Architecture

This document describes the current implementation of `mb-dsl-compiler` for reviewers, contributors, and callers. The project is a **small embeddable DSL compiler frontend and toolchain prototype for the MoonBit ecosystem**, not a general-purpose compiler or standalone product.

## 1. Project scope

`mb-dsl-compiler` turns a DSL source string into:

1. A typed evaluation result (`Value`).
2. Compilable MoonBit source.
3. Structured diagnostics (`DiagnosticBag`).
4. Optimization status and statistics.

The current version is `0.9.1`. Module, CLI, REPL, and LSP serverInfo versions come from `version.mbt` and are checked by `scripts/verify-version.sh`.

### 1.1 Intended use cases

- Evaluating configuration expressions.
- Evaluating rule expressions.
- Teaching and providing a reference implementation of a compiler frontend.
- Prototyping embedded DSLs in the MoonBit ecosystem.

### 1.2 Explicit boundaries

This project is not:

- A general-purpose programming language compiler.
- A full module system with package management.
- An LSP backend with complete symbol resolution and incremental synchronization (basic LSP and REPL are implemented).
- A full backend that emits native binaries or wasm artifacts.

## 2. Core pipeline

Unified entry point:

```text
compile(src, config) -> CompileResult
```

`CompileResult` returns:

- `value : Value`
- `code : String`
- `diagnostics : DiagnosticBag`
- `optimized : Bool`
- `success() -> Bool`

Full pipeline:

```text
source string
  -> tokenize
  -> token boundary validation
  -> parse_tokens_with_diagnostics
  -> semantic_check
  -> check
  -> diagnostics.merge
  -> optimize_with_passes
  -> eval_value_stmts_with_functions
  -> generate
  -> CompileResult
```

Multi-file entry point:

```text
build_project(sources, entry, config) -> ProjectResult
  -> build_module_graph: parse sources, detect duplicate names, check imports,
     detect cycles, and perform topological sorting
  -> merge_program: merge statements and exports in dependency-first order
  -> compile_program: reuse the unified pipeline above
  -> ProjectResult { result : CompileResult, graph : ModuleGraph }
```

`compile()` and `compile_program()` share the same backend pipeline. The former starts from a source string; the latter starts from an already parsed `Program`.

### 2.1 Compilation configuration

`CompileConfig` controls checking and optimization:

| Factory | check | optimize | passes |
|---|---:|---:|---|
| `default()` | yes | yes | default pass sequence |
| `fast()` | no | no | none |
| `check_only()` | yes | no | none |
| `optimize_only()` | no | yes | default pass sequence |
| `with_passes(passes)` | yes | yes | custom sequence |

Default optimization passes:

1. `constant-folding`: type-preserving constant folding, recursively folding subexpressions in calls and array elements.
2. `dead-let-elimination`: removes `let` bindings that are no longer used, while preserving the binding that is the program's final value.

`OptimizeStats` tracks `folded`, `simplified`, and `eliminated`, and provides `changed()`, `total()`, and `merge()`.

## 3. Language capabilities

### 3.1 Literals

- Integers: `1`, `42`
- Booleans: `true`, `false`
- Strings: `"hello"`, with `\n`, `\t`, `\"`, and `\\`
- Arrays: `[1, 2, 3]`

### 3.2 Statements and expressions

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
expression := comparison
comparison := addition ( ( ">" | "<" ) addition )*
addition   := multiplication ( ( "+" | "-" ) multiplication )*
multiplication := atom ( ( "*" | "/" ) atom )*
atom       := number | bool | string | array | ident
           | ident "(" args ")"
           | "(" expression ")"
           | "if" expression "then" expression "else" expression
array      := "[" [ expression ( "," expression )* ] "]"
args       := expression ( "," expression )*
```

### 3.3 Type rules

| Expression | Type |
|---|---|
| Numbers, arithmetic | `Int` |
| Booleans, comparisons | `Bool` |
| Strings | `String` |
| Arrays | `Array[T]`; element types must be compatible; empty array is `Array[Unknown]` |
| `if` | Condition must be `Bool`; branch types must be compatible |
| `let x : T = e` | `e` must be compatible with `T` |
| Function calls | Argument count and types must match the function signature |

Type annotations support `Int` / `Bool` / `String` / `Array[T]` and named struct types. `Array` is equivalent to `Array[T]` with an unknown element type. Explicit annotations use strict compatibility; `Unknown` does not unconditionally match any declared type.

### 3.4 Builtin functions

The builtin table contains:

- `abs`
- `max`
- `min`
- `sum`
- `sum_array`
- `len`
- `first`
- `last`

`sum_array([1, 2, 3])` returns `6`. `len` supports strings and arrays.

## 4. Module structure

| Module | Responsibility |
|---|---|
| `token.mbt` | `TokenKind` / `Token` and factory functions |
| `tokenizer.mbt` | Source text → token stream; recognizes string escapes, array brackets, and colons |
| `ast.mbt` | `Expr` / `Stmt` / `TypeAnn` / `Param` / `Program` |
| `parser.mbt` | Recursive-descent parsing, error recovery, type annotations, module imports, structs, and generics |
| `module.mbt` | Source files, module graph, dependency checks, cycle detection, topological sorting, visibility checks, and merging |
| `checker.mbt` | Legacy compatibility checks: `CheckReport` |
| `semantic.mbt` | Type rules, function signatures, annotation checks, and array element consistency |
| `source_map.mbt` | Statement index → source position mapping |
| `diagnostic.mbt` | `Severity` / `Diagnostic` / `DiagnosticBag`; diagnostics may carry a file source |
| `diagnostic_render.mbt` | Line/column locations, source context, and diagnostic rendering |
| `error_catalog.mbt` | Stable diagnostic code catalog |
| `value.mbt` | `Int` / `Bool` / `Array` / `String` runtime values |
| `eval.mbt` | Legacy Int interpreter kept for compatibility |
| `eval_value.mbt` | Main typed evaluator with arrays, functions, builtins, and recursion depth protection |
| `builtin.mbt` | Builtin registry, dispatch, and shared signatures |
| `function.mbt` | Function definition table, call collection, and dependency validation |
| `optimizer.mbt` | Composable optimization pass pipeline |
| `formatter.mbt` | AST → normalized source text |
| `codegen.mbt` | AST → compilable MoonBit source |
| `visitor.mbt` | AST traversal, statistics, variable collection, substitution, and call detection |
| `cli.mbt` | Command parsing, output formats, and exit status |
| `repl.mbt` | Interactive sessions: persistent environment, line-by-line evaluation, command parsing, and result rendering |
| `jsonrpc.mbt` | JSON-RPC 2.0: request parsing, response construction, standard error codes, frame parsing, and UTF-8 byte length |
| `lsp.mbt` | LSP server: lifecycle, documents, diagnostics, hover, completion, definitions, semantic tokens, signature help, and code actions |
| `lsp_symbols.mbt` | Static symbol table: AST extraction of variable/function/struct/field positions and details |
| `version.mbt` | Shared product name and version |
| `compiler.mbt` | Unified `compile()` / `compile_program()` / `build_project()`, configuration, results, and convenience APIs |
| `cmd/main` | Executable CLI |

## 5. Key data structures

### 5.1 AST

```text
Expr
 ├─ Num(Int)
 ├─ BoolLit(Bool)
 ├─ StringLit(String)
 ├─ ArrayLit(Array[Expr])
 ├─ Var(String)
 ├─ Binary(String, Expr, Expr)
 ├─ Compare(String, Expr, Expr)
 ├─ If(Expr, Expr, Expr)
 ├─ Call(String, Array[Expr])
 ├─ StructLit(String, Array[(String, Expr)])
 └─ FieldAccess(Expr, String)

Stmt
 ├─ Let(String, TypeAnn, Expr)
 ├─ ExprStmt(Expr)
 ├─ FunctionDefinition(String, Array[String], Array[Param], TypeAnn, Expr)
 └─ StructDefinition(String, Array[Param])

TypeAnn
 ├─ Unknown
 ├─ TInt
 ├─ TBool
 ├─ TString
 ├─ TArray(TypeAnn)
 ├─ TNamed(String)
 └─ TVar(String)

Program {
  module_name : String
  imports : Array[String]
  stmts : Array[Stmt]
  exports : Array[String]
}

ModuleUnit { name : String, file : String, program : Program }
ModuleGraph { units : Array[ModuleUnit], diagnostics : DiagnosticBag }
```

### 5.2 Diagnostics

```text
Severity { Error | Warning | Info }

Diagnostic {
  severity : Severity
  code : String
  message : String
  position : Int
  file : String
}

DiagnosticBag { items : Array[Diagnostic] }
```

Diagnostic code ranges:

- `E000`–`E003`: source and token errors.
- `E010`–`E024`: syntax, annotations, array brackets, calls, and return annotations.
- `E025`–`E027`: `pub` placement and module/import name syntax.
- `E030`–`E033`: duplicate modules, unknown imports, circular dependencies, and missing entry.
- `E034`–`E037`: struct syntax, unknown structs, unknown fields, and invalid field access.
- `E038`: generic type parameter syntax.
- `E101`–`E106`: type and operation errors.
- `W001` / `I001`: non-blocking hints.
- `ECLI`: command-line argument errors.
- `E999`: unclassified internal diagnostics.

### 5.3 Value system

```text
ValueKind { IntType | BoolType | ArrayType | StringType }

Value
 ├─ IntVal(Int)
 ├─ BoolVal(Bool)
 ├─ ArrayVal(Array[Value])
 └─ StringVal(String)
```

### 5.4 Compilation configuration and result

```text
CompileConfig {
  do_optimize : Bool
  do_check : Bool
  passes : Array[OptimizePass]
}

CompileResult {
  value : Value
  code : String
  diagnostics : DiagnosticBag
  optimized : Bool
}
```

## 6. CLI contract

Commands:

```text
eval     Evaluate; default command
check    Run full checking
codegen  Output generated MoonBit source
format   Output normalized source
build    Compile multi-module source in a directory; [entry] defaults to main
repl     Start an interactive session with persistent variables/functions
help     Show help
version  Show version
```

Options:

```text
--no-check
--no-optimize
--json
--text
```

Exit codes:

| Exit code | Meaning |
|---:|---|
| 0 | Success |
| 1 | Compilation or diagnostic error |
| 2 | Command-line argument error |

Examples:

```text
moon run cmd/main -- eval "sum_array([1, 2, 3])"
moon run cmd/main -- eval "let xs : Array[String] = [\"a\", \"b\"]; first(xs)"
moon run cmd/main -- eval "fn add(x : Int, y : Int) -> Int = x + y; add(1, 2)"
moon run cmd/main -- codegen "fn add(x : Int, y : Int) -> Int = x + y; add(1, 2)"
moon run cmd/main -- format "[1,2]"
moon run cmd/main -- build ./examples/modules main
moon run cmd/main -- repl
```

## 7. Code generation

The code generator emits only the builtin helper definitions that are actually used, avoiding unused-function warnings.

For example:

```text
sum_array([1, 2, 3])
```

generates:

```text
fn mb_sum_array(v : Array[Int]) -> Int { ... }

fn main() -> Unit {
  let _ = mb_sum_array([1, 2, 3])
}
```

`len` selects `mb_len_string` or generic `mb_len_generic` through lightweight type inference. `first` / `last` use generic helpers. Type annotations map to MoonBit types such as `Array[String]`, and return annotations are written into generated function signatures.

Generated-code compilability is verified in CI by `scripts/verify-codegen.sh`.

## 8. Verification

Current verification commands:

```text
bash scripts/verify-version.sh
moon check
moon test
bash scripts/verify-codegen.sh
bash scripts/verify-lsp.sh
bash scripts/coverage.sh
moon bench --no-parallelize
python scripts/mutation_test.py
```

Test layers:

| Layer | Coverage |
|---|---|
| Lexing | Numbers, identifiers, keywords, string escapes, array brackets, colons |
| Parsing | Operator precedence, `if`, functions, type annotations, arrays, error recovery |
| Diagnostics | Diagnostic codes, line/column locations, source context, diagnostic merging |
| Semantics | Type rules, call signatures, annotation checks, array element consistency |
| Evaluation | Int / Bool / String / Array, builtins, user functions, depth protection |
| Optimization | Constant folding, type-preserving folding, dead-binding elimination, custom pass sequences |
| Formatting | Compact/default modes, string escapes, arrays, functions, type annotations |
| Code generation | On-demand helpers, type annotations, compilable generated code |
| Module system | `Program` parsing, module graph, duplicate/unknown-import/cycle diagnostics, topological sorting, multi-file merge compilation |
| Type system | struct declaration/construction/field access, generic functions and type variables, annotations, diagnostics, codegen, formatting, value rendering |
| LSP | JSON-RPC, frame parsing, UTF-8 byte length, lifecycle, diagnostics, document sync, hover, completion, definitions |
| REPL | Session persistence, failure isolation, command parsing, type queries, result rendering, BOM compatibility |
| CLI | Command parsing, JSON/text output, exit codes, `build` / `repl` arguments |
| Property tests | Deterministic random expression consistency |

See the [test matrix](test-matrix.md) for details.

## 9. Engineering governance

- `CHANGELOG.md`: version history.
- `CONTRIBUTING.md`: contribution and acceptance process.
- `.github/workflows/ci.yml`: three-platform check / build / test, generated-code and LSP client verification, coverage, benchmarks, and mutation testing.
- `.github/workflows/release.yml`: tag-triggered release verification and automated GitHub Release.
- `scripts/verify-codegen.sh`: reproducible generated-code compilation checks.
- `docs/error-codes.md`: stable diagnostic code catalog.
- `docs/language-spec-v1.md`: language specification.
- `docs/test-matrix.md`: test coverage matrix.
- `docs/benchmarks.md`: benchmark methodology and baselines.

## 10. Current boundaries

1. User-defined generic functions `fn name[T](...)` are supported, and call sites specialize return types from actual argument types.
2. `Unknown` remains only for unannotated parameters, forward references, and empty-array elements; explicit annotations use strict compatibility.
3. The module system supports `module` / `import` / `pub`, dependency ordering, and cross-module visibility enforcement: a missing `import` or non-`pub` declaration produces `E039`. There is no package manager, and merged modules share a single namespace.
4. REPL supports persistent variables/functions and commands such as `:help`, `:env`, and `:type`. LSP supports streaming diagnostics, hover, dynamic completion, and real definition navigation, but uses full-document synchronization and limits symbol resolution to the current document. Editors must launch the compiled binary rather than `moon run`; incremental compilation is not implemented.
5. Code generation targets MoonBit source, not machine code or wasm.
6. Performance observation includes both native microbenchmarks and coarse CLI baselines. Benchmark output is archived in CI as a trend reference only.

These boundaries are part of the project's scope and do not affect the current DSL frontend pipeline.

## 11. Summary

The architecture can be summarized as:

```text
single AST + multiple backends + configurable pass pipeline + structured diagnostics + verifiable code generation + CLI
```

The project provides a complete pipeline from source to values, diagnostics, formatted text, and MoonBit source. It remains a small DSL toolchain prototype rather than a general commercial compiler product.
