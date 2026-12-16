# LSP 使用说明

`mb-dsl-compiler` 内置一个基于 stdio 的 Language Server，遵循 LSP 与 JSON-RPC 2.0 协议，为编辑器提供诊断、悬停类型提示、补全与定义跳转。

## 启动

```bash
moon build
./_build/native/debug/build/cmd/lsp/lsp        # Linux/macOS
_build\native\debug\build\cmd\lsp\lsp.exe       # Windows
```

> 编辑器集成必须使用编译后的二进制。`moon run cmd/lsp` 是编译运行包装器，不会把 stdin 逐帧转发给服务器，会导致客户端等待响应时超时。开发调试可用 `moon run cmd/lsp < input.bin` 做批处理验证，但不适用于真实编辑器。

服务器通过 stdin 接收 LSP 帧，通过 stdout 返回响应帧，采用**逐帧读取、即时响应**的长连接模式：读到一个完整帧就处理并写出响应，不等待 EOF。启动时不应输出任何非协议内容到 stdout。

编辑器配置示例（以 VS Code 的 `client/server` 模式为例）：将编译产物 `_build/native/debug/build/cmd/lsp/lsp`（Windows 为 `lsp.exe`）配置为语言服务器命令，语言 ID 使用 `mb-dsl`，文件扩展名 `.dsl`。

## 帧格式

采用 LSP 标准帧：

```text
Content-Length: <字节数>\r\n
\r\n
<JSON-RPC 消息体>
```

`Content-Length` 按 UTF-8 字节数计算（协议层提供 `utf8_byte_length`），确保中文内容不会错位。实现支持 CRLF 与 LF 两种换行。

## 支持的能力

`initialize` 响应中声明：

| 能力 | 值 | 说明 |
|---|---|---|
| `hoverProvider` | `true` | 悬停显示类型 |
| `completionProvider` | `true` | 触发字符 `.` |
| `definitionProvider` | `true` | 定义跳转 |
| `semanticTokensProvider` | `true` | 8 类 token legend，支持 full 请求 |
| `signatureHelpProvider` | `true` | 触发字符 `(` 与 `,` |
| `codeActionProvider` | `true` | 基于诊断的 quickfix |
| `textDocumentSync` | `2` | 全量同步（incremental = 0） |

### 生命周期

- `initialize`：返回能力集与服务器信息（`name: mb-dsl-compiler`）。
- `initialized`：客户端通知，服务器忽略。
- `shutdown`：返回 `null`，标记服务器进入关闭态。
- `exit`：退出进程。

### 文档同步

- `textDocument/didOpen`：登记文档并立即发布诊断。
- `textDocument/didChange`：读取最后一个 `contentChanges` 文本，更新文档并重新发布诊断。
- `textDocument/didClose`：移除文档并发布空诊断，清除编辑器标记。

诊断通过 `textDocument/publishDiagnostics` 通知发布，包含：
- `range`：诊断位置（LSP 0-based 行列）。
- `severity`：`Error=1`、`Warning=2`、`Info=3`。
- `code`：稳定的 DSL 错误码（如 `E102`）。
- `source`：固定为 `mb-dsl`。
- `message`：诊断描述。

### 悬停（hover）

`textDocument/hover` 返回光标所在 token 的类型描述（Markdown），例如：

```json
{"contents":{"kind":"markdown","value":"`Int`"}}
```

类型推断复用 REPL 会话能力：服务器在文档上下文中执行语句，再查询标识符类型。关键字返回 `keyword <name>`，未知标识符返回其字面文本。

### 补全（completion）

`textDocument/completion` 根据光标前的标识符前缀返回候选，覆盖：
- 关键字：`let`、`fn`、`struct`、`module`、`import`、`pub`、`if`、`then`、`else`、`true`、`false`
- 内建类型：`Int`、`Bool`、`String`、`Array`
- 内建函数：`len`、`first`、`last`
- **当前文档的动态符号**：变量（`kind=6`）、函数（`kind=3`，含签名 detail）、struct（`kind=23`）与字段名（`kind=5`）

动态符号通过 `lsp_symbols.mbt` 从 AST 静态提取，不执行源码，无副作用。关键字与内建候选 `kind` 为 `14`（Variable）。

### 定义跳转（definition）

`textDocument/definition` 从光标标识符出发，在当前文档符号表中查找同名声明，返回其精确位置（0-based 行列）。支持变量、函数、struct 与字段；未找到符号时返回 `null`。符号定位基于静态 AST 提取，不做跨文件或跨模块解析。

### Semantic tokens（语义高亮）

`textDocument/semanticTokens/full` 返回 LSP 标准 5 元组增量数据（`deltaLine`、`deltaStartChar`、`length`、`tokenType`、`tokenModifiers`）。legend 的 8 种类型为 `keyword`、`variable`、`function`、`type`、`number`、`string`、`operator`、`property`；修饰符集为空。标点 token 不发送，标识符根据前序/后序 token 与首字母大小写分类。

### 签名帮助（signatureHelp）

`textDocument/signatureHelp` 从光标向左定位最近的未闭合调用括号，返回函数名与参数列表。用户函数签名从 AST 提取（含类型注解与返回类型），内置函数由 `builtin_arity` 生成占位参数。`activeParameter` 依据当前括号内已出现的逗号数量计算。

### 代码动作（codeAction）

`textDocument/codeAction` 读取请求上下文中的诊断，按错误码生成 quickfix：

| 诊断 | 修复 |
|---|---|
| `E001` 未定义变量 | 在诊断位置插入 `let <name> = 0;` |
| `E017` 未知函数 | 在诊断位置插入 `fn <name>() = 0;` |
| `W001` 零字面量 | 将 `0` 替换为 `1` |

每个动作返回标准的 `edit.changes[uri]` TextEdit 列表，并携带关联的 diagnostics。

## 架构

LSP 采用与 REPL 一致的纯逻辑 + IO 分离：

| 模块 | 职责 |
|---|---|
| `jsonrpc.mbt` | JSON-RPC 2.0：请求解析、响应/通知构造、标准错误码、帧解析、UTF-8 字节长度 |
| `lsp.mbt` | 服务器状态机：生命周期、文档管理、诊断、hover、补全、定义跳转、semantic tokens、签名帮助、代码动作 |
| `lsp_symbols.mbt` | 静态符号表：从 AST 提取变量/函数/struct/字段的声明位置与详情 |
| `cmd/lsp/main.mbt` | stdio 入口：逐帧读取（`read_until` + `read_exactly`）、即时分发与响应 |

核心类型：`RpcError`、`RequestId`、`RpcRequest`、`LspServer`、`LspDocument`、`LspOutcome`、`Symbol`、`SymbolKind`。

## 错误码

JSON-RPC 层使用标准错误码：
- `-32700`：JSON 解析错误
- `-32600`：无效请求（版本不符、缺少 method 等）
- `-32601`：方法未找到
- `-32602`：无效参数
- `-32603`：内部错误

## 已知边界

- 文档同步为全量模式（`textDocumentSync: 2`），未实现增量 range 编辑。
- 定义跳转与补全的符号解析限于当前文档，不支持跨文件/跨模块。
- hover 的类型推断基于重放文档语句，对有副作用或错误的语句会跳过。
- 编辑器集成需使用编译后的二进制，而非 `moon run` 包装器。
