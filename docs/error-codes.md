# Diagnostic Code Catalog

Diagnostic codes are part of the stable public contract of `mb-dsl-compiler`. Callers should branch on codes rather than message text.

## Error codes

| Code | Name | Severity | Meaning | Suggested action |
|---|---|---|---|---|
| `E000` | `EMPTY_SOURCE` | Error | The source contains no valid tokens | Check whether the input is empty |
| `E001` | `UNDEFINED_VARIABLE` | Error | A variable is used before being defined | Add a `let` binding before the use |
| `E002` | `UNKNOWN_CHARACTER` | Error | The language does not support a character | Remove the invalid character or add syntax support |
| `E003` | `UNMATCHED_PARENTHESIS` | Error | Parentheses are unmatched or unclosed | Check that `(` and `)` are paired |
| `E010` | `EXPECTED_EXPRESSION` | Error | An expression was expected | Check the right-hand side of an operator or a statement body |
| `E011` | `EXPECTED_SEMICOLON` | Error | A semicolon is missing between statements | Add `;` between statements |
| `E012` | `UNEXPECTED_TOKEN` | Error | Unexpected token | Check the syntax at the current position |
| `E013` | `EXPECTED_IDENTIFIER` | Error | Missing identifier after `let` | Use `let name = ...` |
| `E014` | `EXPECTED_ASSIGN` | Error | Missing assignment after a variable name | Add `=` |
| `E015` | `EXPECTED_THEN` | Error | `if` is missing `then` | Add the `then` branch |
| `E016` | `EXPECTED_ELSE` | Error | `if` is missing `else` | Add the `else` branch |
| `E017` | `UNKNOWN_FUNCTION` | Error | A call targets an undefined function | Define the function first or use a builtin |
| `E018` | `CALL_ARITY_MISMATCH` | Error | The number of call arguments is wrong | Check the number of parameters and arguments |
| `E019` | `CALL_DEPTH_EXCEEDED` | Error | Function recursion exceeded 32 levels | Remove recursion or rewrite as an iterative expression |
| `E020` | `UNKNOWN_TYPE` | Error | The type annotation is not recognized | Use `Int` / `Bool` / `String` / `Array` |
| `E021` | `ANNOTATION_MISMATCH` | Error | The value does not match its type annotation | Adjust the annotation or initial value type |
| `E022` | `ARRAY_ELEMENT_TYPE` | Error | Array element types are inconsistent | Make all element types compatible |
| `E023` | `UNMATCHED_BRACKET` | Error | Array brackets are unmatched | Check that `[` and `]` are paired |
| `E024` | `RETURN_TYPE_MISMATCH` | Error | The function body does not match the return annotation | Adjust the return annotation or function body type |
| `E025` | `INVALID_PUB` | Error | `pub` does not precede a function or let declaration | Move `pub` before the declaration |
| `E026` | `EXPECTED_MODULE_NAME` | Error | Missing module name after `module` | Provide a valid identifier as the module name |
| `E027` | `EXPECTED_IMPORT_NAME` | Error | Missing module name after `import` | Provide the module name to import |
| `E030` | `DUPLICATE_MODULE` | Error | Multiple files declare the same module name | Keep module names unique |
| `E031` | `UNKNOWN_IMPORT` | Error | The imported module does not exist | Check the module name or add the source file |
| `E032` | `CIRCULAR_IMPORT` | Error | Module dependencies form a cycle | Break the circular dependency |
| `E033` | `ENTRY_NOT_FOUND` | Error | The requested entry module does not exist | Check the entry name or module declaration |
| `E034` | `STRUCT_SYNTAX` | Error | Invalid struct declaration or literal syntax | Check the struct declaration and construction format |
| `E035` | `UNKNOWN_STRUCT` | Error | A struct type was used before declaration | Declare the struct or fix the type name |
| `E036` | `UNKNOWN_FIELD` | Error | The field does not exist on the struct type | Check the field name and struct declaration |
| `E037` | `INVALID_FIELD_ACCESS` | Error | The receiver of a field access is not a struct value | Use `.` only on struct values |
| `E038` | `GENERIC_SYNTAX` | Error | Invalid generic type parameter syntax | Check the `[T, U]` parameter list |
| `E039` | `INVISIBLE_NAME` | Error | Cross-module reference to a name that was not imported or not marked `pub` | Import the defining module and mark the declaration as `pub` |
| `E101` | `TYPE_MISMATCH_LHS` | Error | The left operand has the wrong type | Use an `Int` left operand |
| `E102` | `TYPE_MISMATCH_RHS` | Error | The right operand has the wrong type | Use an `Int` right operand |
| `E103` | `DIVISION_BY_ZERO` | Error | The divisor is zero | Ensure the divisor is non-zero |
| `E104` | `INVALID_CONDITION` | Error | The `if` condition is not `Bool` | Use a comparison expression as the condition |
| `E105` | `BRANCH_TYPE_MISMATCH` | Error | `if` branches have different types | Make both branches return the same type |
| `E106` | `UNKNOWN_OPERATOR` | Error | Unknown operator | Use `+ - * / > <` |
| `E999` | `INTERNAL` | Error | Unclassified diagnostic | Usually indicates an implementation defect |

## Warning codes

| Code | Name | Severity | Meaning | Suggested action |
|---|---|---|---|---|
| `W001` | `ZERO_LITERAL` | Warning | A zero literal appears | Confirm that this is intentional |

## Info codes

| Code | Name | Severity | Meaning | Suggested action |
|---|---|---|---|---|
| `I001` | `DIVISION_OPERATION` | Info | A division operation is used | Confirm that the divisor is non-zero |

## CLI codes

| Code | Meaning | Exit code |
|---|---|---:|
| `ECLI` | Command-line argument error | 2 |

## Rendering formats

Text format:

```text
E001 error: undefined variable: x @ pos 8
```

Source-context format:

```text
E001 error: undefined variable: x
  --> 1:9
   |
 1 | let y = 1; x
   |         ^
```

JSON-style results contain:

```json
{
  "command": "eval",
  "success": true,
  "value": "7",
  "diagnostics": 0,
  "errors": 0,
  "optimized": true,
  "code": "fn main() -> Unit { ... }"
}
```

Callers can use:

```moonbit
let code = @mb-dsl-compiler.DiagnosticCode::from_text("E001")
let text = code.text()
let description = code.description()
let catalog = @mb-dsl-compiler.render_diagnostic_catalog()
```
