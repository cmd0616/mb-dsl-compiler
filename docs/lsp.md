# LSP 使用说明

`mb-dsl-compiler` 内置一个基于 stdio 的 Language Server，遵循 LSP 与 JSON-RPC 2.0 协议，为编辑器提供诊断、悬停类型提示、补全与定义跳转。

## 启动

```bash
moon run cmd/lsp
```

服务器通过 stdin 接收 LSP 帧，通过 stdout 返回响应帧。启动时不应输出任何非协议内容到 stdout。

编辑器配置示例（以 VS Code 的 `client/server` 模式为例）：将 `moon run cmd/lsp` 包装为可执行文件后，作为语言服务器命令配置，语言 ID 使用 `mb-dsl`，文件扩展名 `.dsl`。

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

每个候选项的 `kind` 为 `14`（Variable）。

### 定义跳转（definition）

`textDocument/definition` 返回当前文档起始位置作为占位定义。完整符号解析尚未实现。

## 架构

LSP 采用与 REPL 一致的纯逻辑 + IO 分离：

| 模块 | 职责 |
|---|---|
| `jsonrpc.mbt` | JSON-RPC 2.0：请求解析、响应/通知构造、标准错误码、帧解析、UTF-8 字节长度 |
| `lsp.mbt` | 服务器状态机：生命周期、文档管理、诊断生成、hover、补全、定义跳转 |
| `cmd/lsp/main.mbt` | stdio 入口：读取全部输入、逐帧分发、写出响应帧 |

核心类型：`RpcError`、`RequestId`、`RpcRequest`、`LspServer`、`LspDocument`、`LspOutcome`。

## 错误码

JSON-RPC 层使用标准错误码：
- `-32700`：JSON 解析错误
- `-32600`：无效请求（版本不符、缺少 method 等）
- `-32601`：方法未找到
- `-32602`：无效参数
- `-32603`：内部错误

## 已知边界

- 文档同步为全量模式（`textDocumentSync: 2`），未实现增量 range 编辑。
- 定义跳转返回占位位置，未实现跨符号解析。
- hover 的类型推断基于重放文档语句，对有副作用或错误的语句会跳过。
- 补全候选为静态集合，未基于当前会话的自定义符号动态生成。
