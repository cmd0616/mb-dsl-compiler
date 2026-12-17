# LSP Guide

`mb-dsl-compiler` includes a stdio-based language server that follows LSP and JSON-RPC 2.0, providing diagnostics, hover type hints, completion, and definition navigation for editors.

## Starting the server

```bash
moon build
./_build/native/debug/build/cmd/lsp/lsp        # Linux/macOS
_build\native\debug\build\cmd\lsp\lsp.exe       # Windows
```

> Editor integrations must launch the compiled binary. `moon run cmd/lsp` is a compile-and-run wrapper and does not forward stdin frame by frame, so clients will time out waiting for responses. For development, `moon run cmd/lsp < input.bin` can validate batched input, but it is not suitable for real editors.

The server reads LSP frames from stdin and writes response frames to stdout in a long-lived session: it processes and responds to each complete frame immediately without waiting for EOF. It must not write any non-protocol content to stdout.

For an editor configuration such as VS Code `client/server` mode, configure the compiled binary `_build/native/debug/build/cmd/lsp/lsp` (`lsp.exe` on Windows) as the language server command, use language ID `mb-dsl`, and associate the `.dsl` file extension.

## Frame format

The server uses standard LSP frames:

```text
Content-Length: <byte count>\r\n
\r\n
<JSON-RPC message body>
```

`Content-Length` is the UTF-8 byte count (provided by `utf8_byte_length`), so non-ASCII content cannot shift frame boundaries. Both CRLF and LF line endings are accepted.

## Supported capabilities

The `initialize` response declares:

| Capability | Value | Notes |
|---|---|---|
| `hoverProvider` | `true` | Hover shows types |
| `completionProvider` | `true` | Trigger character `.` |
| `definitionProvider` | `true` | Definition navigation |
| `semanticTokensProvider` | `true` | 8-type token legend, full requests |
| `signatureHelpProvider` | `true` | Trigger characters `(` and `,` |
| `codeActionProvider` | `true` | Diagnostic-driven quick fixes |
| `textDocumentSync` | `2` | Full sync (incremental = 0) |

### Lifecycle

- `initialize`: returns capabilities and server info (`name: mb-dsl-compiler`).
- `initialized`: client notification; ignored by the server.
- `shutdown`: returns `null` and marks the server as shutting down.
- `exit`: exits the process.

### Document synchronization

- `textDocument/didOpen`: registers a document and immediately publishes diagnostics.
- `textDocument/didChange`: reads the last `contentChanges` text, updates the document, and republishes diagnostics.
- `textDocument/didClose`: removes the document and publishes empty diagnostics to clear editor markers.

Diagnostics are published through `textDocument/publishDiagnostics` and include:

- `range`: diagnostic position using LSP 0-based line/character coordinates.
- `severity`: `Error=1`, `Warning=2`, `Info=3`.
- `code`: stable DSL error code such as `E102`.
- `source`: always `mb-dsl`.
- `message`: human-readable diagnostic message.
- `data.suggestedSymbol`: structured symbol hint for eligible quick fixes.

### Hover

`textDocument/hover` returns a Markdown type description for the token under the cursor, for example:

```json
{"contents":{"kind":"markdown","value":"`Int`"}}
```

Type inference reuses REPL session capabilities: the server evaluates statements in document context and then queries the identifier type. Keywords return `keyword <name>`; unknown identifiers return their literal text.

### Completion

`textDocument/completion` returns candidates based on the identifier prefix before the cursor:

- Keywords: `let`, `fn`, `struct`, `module`, `import`, `pub`, `if`, `then`, `else`, `true`, `false`
- Builtin types: `Int`, `Bool`, `String`, `Array`
- Builtin functions: `len`, `first`, `last`
- **Dynamic symbols in the current document**: variables (`kind=6`), functions (`kind=3`, with signature detail), structs (`kind=23`), and field names (`kind=5`)

Dynamic symbols are extracted statically from the AST by `lsp_symbols.mbt`; source code is not executed and has no side effects. Keywords and builtin candidates use `kind=14` (Variable).

### Definition navigation

`textDocument/definition` starts from the identifier under the cursor, looks up a declaration with the same name in the current document symbol table, and returns its exact 0-based position. Variables, functions, structs, and fields are supported; `null` is returned when no symbol is found. Symbol lookup is based on static AST extraction and does not perform cross-file or cross-module resolution.

### Semantic tokens

`textDocument/semanticTokens/full` returns standard LSP 5-tuple delta data: `deltaLine`, `deltaStartChar`, `length`, `tokenType`, and `tokenModifiers`. The 8-type legend is `keyword`, `variable`, `function`, `type`, `number`, `string`, `operator`, and `property`; the modifier set is empty. Punctuation tokens are not sent, and identifiers are classified by surrounding tokens and initial letter case.

### Signature help

`textDocument/signatureHelp` locates the nearest unclosed call parenthesis to the left of the cursor and returns the function name and parameter list. User function signatures are extracted from the AST, including type annotations and return types; builtin signatures use placeholder parameters from `builtin_arity`. `activeParameter` is computed from the number of commas already present inside the current parentheses.

### Code actions

`textDocument/codeAction` reads diagnostics from the request context and creates quick fixes by diagnostic code:

| Diagnostic | Fix |
|---|---|
| `E001` undefined variable | Insert `let <name> = 0;` at the diagnostic position |
| `E017` unknown function | Insert `fn <name>() = 0;` at the diagnostic position |
| `W001` zero literal | Replace `0` with `1` |

Each action returns a standard `edit.changes[uri]` TextEdit list and includes the related diagnostics.

## Architecture

The LSP uses the same pure-logic/IO split as the REPL:

| Module | Responsibility |
|---|---|
| `jsonrpc.mbt` | JSON-RPC 2.0: request parsing, response/notification construction, standard error codes, frame parsing, UTF-8 byte length |
| `lsp.mbt` | Server state machine: lifecycle, document management, diagnostics, hover, completion, definition navigation, semantic tokens, signature help, code actions |
| `lsp_symbols.mbt` | Static symbol table: AST extraction of variable/function/struct/field positions and details |
| `cmd/lsp/main.mbt` | stdio entry point: frame-by-frame reading (`read_until` + `read_exactly`), immediate dispatch, and responses |

Core types: `RpcError`, `RequestId`, `RpcRequest`, `LspServer`, `LspDocument`, `LspOutcome`, `Symbol`, `SymbolKind`.

## Error codes

The JSON-RPC layer uses standard error codes:

- `-32700`: JSON parse error
- `-32600`: Invalid request (wrong version, missing method, etc.)
- `-32601`: Method not found
- `-32602`: Invalid parameters
- `-32603`: Internal error

## Known boundaries

- Document synchronization is full (`textDocumentSync: 2`); incremental range edits are not implemented.
- Definition navigation and completion symbol lookup are limited to the current document; cross-file/cross-module resolution is not supported.
- Hover type inference replays document statements; statements with side effects or errors are skipped.
- Editor integrations must launch the compiled binary, not the `moon run` wrapper.
