# Language Specification v1

This document defines the current v1 language contract of `mb-dsl-compiler`.

## 1. Lexical elements

- Integers: decimal literals such as `1` and `42`.
- Booleans: `true` and `false`.
- Strings: double-quoted text with `\n`, `\t`, `\"`, and `\\` escapes.
- Identifiers: letters, digits, and underscores; they cannot start with a digit.
- Keywords: `let`, `fn`, `struct`, `module`, `import`, `pub`, `if`, `then`, `else`, `true`, `false`.
- Builtin types: `Int`, `Bool`, `String`, `Array`, and `Array[T]`.
- Operators: `+`, `-`, `*`, `/`, `>`, `<`.
- Punctuation: `;`, `,`, `:`, `.`, `=`, `(`, `)`, `[`, `]`, `{`, `}`.

Unknown characters produce `E002`. Unmatched parentheses produce `E003`, and unmatched array brackets produce `E023`.

## 2. Program structure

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

Binding rules:

- `let` introduces a variable binding. An optional annotation is checked against the initial value with strict compatibility rules.
- `fn` defines a single-expression function body. Parameters may carry type annotations, and `-> T` declares the return type.
- A function name may be followed by a type parameter list `[T, U]`. Type variables can be used in parameter and return annotations, for example `fn identity[T](x : T) -> T = x`. During static checking, a type variable is compatible with any type; at a call site, the return type is specialized from the actual argument types. Invalid type-parameter syntax produces `E038`.
- `module name` declares the module name for a file. `import name` declares a dependency on another module. Both precede statements and are separated by `;`.
- `pub` may only modify `let`, `fn`, and `struct` declarations and marks exported names. Applying it to an expression produces `E025`.
- `struct Name { field: T, ... }` declares a struct type, `Name { field: expr }` constructs a value, and `value.field` accesses a field. The type name must refer to a declared struct (`E035`), the field must exist (`E036`), and field access must target a struct value (`E037`).
- Named type annotations such as `let p : Point = ...` check the struct type name with strict compatibility rules.
- In multi-file builds, module names must be unique (`E030`), imported modules must exist (`E031`), dependencies must not form cycles (`E032`), and the entry module must exist (`E033`).
- Cross-module references require the defining module to be imported and the declaration to be marked `pub`; otherwise `E039` is reported. After merging, evaluation still uses a single shared namespace.
- Array literals require compatible element types. An empty array is treated as `Array[T]` with an unknown element type.
- Function signatures are registered before semantic checking, so calls before definitions are allowed.
- Function calls use `name(args)`. User-defined functions take precedence over same-named builtins.
- Comparisons have lower precedence than addition/subtraction, and multiplication/division have higher precedence than addition/subtraction.
- Parentheses override precedence.
- `if` is an expression and requires both `then` and `else` branches.

## 3. Values and evaluation

The v1 value and type rules are:

| Expression | Type and result |
|---|---|
| Number | `Int` |
| `true` / `false` | `Bool` |
| String | `String` |
| Array `[a, b]` | `Array[T]`; element types must be compatible; empty array is `Array[Unknown]` |
| Bound variable | Type of the bound value, with annotations taking precedence |
| `+ - * /` | Accepts only `Int x Int`, produces `Int` |
| `> <` | Accepts only `Int x Int`, produces `Bool` |
| `if c then a else b` | `c` must be `Bool`; both branches must have the same type |
| `abs(x)` / `max(x, y)` / `min(x, y)` / `sum(x, y)` | `Int` parameters, `Int` result |
| `len(x)` | `String` or `Array[T]` parameter, `Int` result |
| `sum_array(x)` | `Array[Int]` parameter, `Int` result |
| `first(x)` / `last(x)` | `Array[T]` parameter, result `T` |

Undefined variables produce `E001` instead of silently evaluating to `0`. Division by zero produces `E103` instead of silently returning `0`. Non-Int operands in arithmetic or comparison produce `E101` / `E102`. A non-Bool condition produces `E104`, and mismatched branch types produce `E105`. Unknown operators produce `E106`. Unknown functions produce `E017`, and wrong argument counts produce `E018`. Function recursion deeper than 32 levels produces `E019` to prevent unbounded runtime recursion.

Source programs can call `abs`, `max`, `min`, `sum`, `sum_array`, `len`, `first`, and `last` directly. `Array` is equivalent to `Array[T]` with an unknown element type; `Array[Int]`, `Array[String]`, and nested arrays can all be declared.

## 4. Static checking

Current checks:

| Rule | Diagnostic code | Severity |
|---|---|---|
| Empty source | `E000` | Error |
| Unknown character | `E002` | Error |
| Unmatched parenthesis | `E003` | Error |
| Undefined variable | `E001` | Error |
| Zero literal | `W001` | Warning |
| Division operation | `I001` | Info |
| Expected expression | `E010` | Error |
| Missing semicolon between statements | `E011` | Error |
| Unexpected token | `E012` | Error |
| Missing identifier after `let` | `E013` | Error |
| Missing assignment after a variable | `E014` | Error |
| `if` missing `then` | `E015` | Error |
| `if` missing `else` | `E016` | Error |
| Unknown function | `E017` | Error |
| Call arity mismatch | `E018` | Error |
| Call depth exceeded | `E019` | Error |
| Unknown type annotation | `E020` | Error |
| Annotation/value mismatch | `E021` | Error |
| Inconsistent array element types | `E022` | Error |
| Unmatched array bracket | `E023` | Error |
| Function return annotation mismatch | `E024` | Error |
| Invalid struct syntax | `E034` | Error |
| Unknown struct type | `E035` | Error |
| Unknown field | `E036` | Error |
| Invalid field access | `E037` | Error |
| Invalid generic type parameter syntax | `E038` | Error |
| Operand/argument type mismatch | `E101` / `E102` | Error |
| Division by zero | `E103` | Error |
| Condition is not Bool | `E104` | Error |
| Branch type mismatch | `E105` | Error |
| Unknown operator | `E106` | Error |

Warnings and info diagnostics do not block evaluation. Errors block optimization and affect `CompileResult::success()`.

The parser uses synchronized recovery: when a semicolon is missing between statements, it records `E011` and resumes at the next token that can start a statement (`let`, `fn`, `if`, number, string, identifier, or `(`). Unknown characters are recorded as `E002` and skipped; bracket problems are recorded as `E003`. All diagnostic positions come from token source offsets and are rendered as line/column locations.

## 5. Compilation configuration

`CompileConfig` controls checking and optimization:

| Constructor | check | optimize | Purpose |
|---|---:|---:|---|
| `default()` | yes | yes | Regular compilation |
| `fast()` | no | no | Fast evaluation |
| `check_only()` | yes | no | Check only |
| `optimize_only()` | no | yes | Optimize only |
| `with_passes(passes)` | yes | yes | Custom optimization pass sequence |

The optimizer is driven by a composable pass sequence. The default order is:

| Pass | Name | Effect |
|---|---|---|
| Constant folding | `constant-folding` | Type-preserving folding of arithmetic, comparisons, and conditionals; also recursively folds call arguments |
| Dead-let elimination | `dead-let-elimination` | Removes `let` bindings that are never used later, while preserving the binding that is the program's final value |

`OptimizeStats` tracks `folded`, `simplified`, and `eliminated` separately; `changed()` reports whether any optimization occurred.

The code generator emits only the builtin helper definitions that are actually used and chooses between string and array versions of `len` through lightweight type inference. Generated code is verified with the MoonBit compiler.

## 6. CLI contract

Supported commands:

```text
moon run cmd/main -- --help
moon run cmd/main -- version
moon run cmd/main -- eval "1 + 2 * 3" --json
moon run cmd/main -- eval "max(3, 9)"
moon run cmd/main -- eval "sum_array([1, 2, 3])"
moon run cmd/main -- eval "let xs : Array[String] = [\"a\", \"b\"]; first(xs)"
moon run cmd/main -- eval "let x : Int = 2 + 3; x"
moon run cmd/main -- eval "fn double(x : Int) -> Int = x * 2; double(21)"
moon run cmd/main -- check "missing(1)"
moon run cmd/main -- codegen "let x = 2 + 3; x * 2"
moon run cmd/main -- format "let x=1+2;x"
```

Exit codes:

| Exit code | Meaning |
|---:|---|
| 0 | Success |
| 1 | Compilation or diagnostic error |
| 2 | Command-line argument error |

## 7. Non-goals

v1 does not promise:

- Type classes or higher-kinded type annotations
- A complete Hindley-Milner type inference implementation
- Private scopes inside modules or cross-file symbol indexing (visibility checks are based on module export tables)
- Real wasm / wasm-gc backend artifacts
- A stable ABI or external plugin protocol
