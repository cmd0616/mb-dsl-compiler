# mb-dsl-compiler

Current version: `0.9.1`

**A small expression DSL compiler for MoonBit** — 完整的编译器前端管线：词法分析 → 递归下降解析 → AST → 静态检查 → 解释执行 / 代码生成。

## 快速开始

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
moon build && ./_build/native/debug/build/cmd/lsp/lsp   # 启动语言服务器（stdio，编辑器用二进制）
```

`cmd/main` 是可运行 CLI，支持 `eval`、`check`、`codegen`、`format`、`build`、`repl`、`help`、`version` 命令，支持文本与 JSON 风格输出，并使用语义化退出码：`0` 成功、`1` 编译错误、`2` 参数错误。`build` 扫描目录中的 `.dsl` / `.mbt` 文件，按模块依赖顺序合并编译，默认入口模块为 `main`。`repl` 启动交互式会话，变量与函数定义跨行持久。`cmd/lsp` 是语言服务器（逐帧流式响应、动态符号补全、真实定义跳转、semantic tokens、签名帮助与代码动作），编辑器须用编译后的二进制，详见 `docs/lsp.md`。

## 为什么需要它

MoonBit 生态缺少一个轻量的、可嵌入的表达式 DSL 编译器示例。本项目提供一个从零实现的编译器前端，展示如何把源码字符串经过完整管线转换为可执行结果或目标代码。

## 核心模块

| 模块 | 职责 |
|---|---|
| `token` | 词法单元定义：`TokenKind` 枚举与 `Token` 结构 |
| `tokenizer` | 词法分析：源码字符串 → Token 序列 |
| `ast` | 抽象语法树：`Expr` / `Stmt` / `TypeAnn` / `Param` / `Program`，覆盖 `Array[T]`、返回注解与模块信息 |
| `parser` | 递归下降解析：支持 `Array[T]`、返回注解、`module` / `import` / `pub` 与错误恢复；旧 API 保持兼容 |
| `module` | 模块系统：源文件解析、模块图、依赖检查、环检测、拓扑排序、跨模块可见性强制与多文件合并 |
| `checker` | 兼容旧 API 的基础检查：零字面量与除法提示 |
| `semantic` | 语义类型检查：Int/Bool/String/Array[T] 规则、严格注解兼容、数组元素一致性与函数签名 |
| `source_map` | 语句索引到源码位置的映射 |
| `diagnostic` | 结构化诊断：`Severity` / `Diagnostic` / `DiagnosticBag`，`from_report()` 保留分级 |
| `value` | 类型化运行时值：`Int` / `Bool` / `Array` / `String` |
| `eval` | 基于 `Map[String, Int]` 的旧版整数解释器 |
| `eval_value` | 类型化求值主后端；带诊断求值，支持数组、内置函数、自定义函数与递归深度保护 |
| `builtin` | 内置函数表与数学、字符串、数组函数派发，含 `sum_array` |
| `function` | 函数定义表、调用点收集、依赖校验与编译期注册 |
| `optimizer` | 可组合优化 pass：保类型常量折叠、死绑定消除与优化统计 |
| `formatter` | AST → 规范化源码文本，覆盖字符串与函数语法 |
| `visitor` | AST 遍历、统计、变量收集、替换与调用检测 |
| `codegen` | 代码生成：AST → 可编译 MoonBit 源码，按需输出泛型数组辅助定义 |
| `compiler` | 统一入口 `compile()`、`compile_program()`、`build_project()`、配置、结果与便捷 API |
| `error_catalog` | 稳定诊断码目录与说明 |
| `diagnostic_render` | 行列定位、源码片段与诊断渲染 |
| `cli` | 命令解析、输出格式、CLI 执行状态与结果渲染 |
| `repl` | 交互式会话：持久变量/函数状态、逐行求值、命令解析与结果渲染 |
| `jsonrpc` | JSON-RPC 2.0：请求解析、响应构造、标准错误码、帧解析与 UTF-8 字节长度 |
| `lsp` | 语言服务器：生命周期、文档管理、诊断发布、hover、动态补全、真实定义跳转、semantic tokens、签名帮助与代码动作 |
| `lsp_symbols` | 静态符号表：AST 提取变量/函数/struct/字段声明位置与详情 |

## 文档

- [架构设计](docs/architecture.md)
- [语言规范 v1](docs/language-spec-v1.md)
- [诊断码目录](docs/error-codes.md)
- [测试矩阵](docs/test-matrix.md)
- [基准说明](docs/benchmarks.md)
- [贡献指南](CONTRIBUTING.md)
- [变更日志](CHANGELOG.md)

## 语言语法

```
程序   := [ "module" ident ";" ] [ "import" ident ";" ]* 语句 ( ";" 语句 )*
语句   := [ "pub" ] "let" ident [ ":" type ] "=" 表达式
       | [ "pub" ] "fn" ident [ "[" typeparams "]" ] "(" params ")" [ "->" type ] "=" 表达式
       | [ "pub" ] "struct" ident "{" fields "}"
       | 表达式
params := ident [ ":" type ] ( "," ident [ ":" type ] )*
fields := ident [ ":" type ] ( "," ident [ ":" type ] )*
typeparams := ident ( "," ident )*
type   := "Int" | "Bool" | "String" | "Array" | "Array[" type "]" | ident
后缀   := 主表达式 ( "." ident )*
主表达式 := ... | ident "{" ( ident ":" 表达式 ( "," ident ":" 表达式 )* )? "}"
表达式 := 比较
比较   := 加法 ( ( ">" | "<" ) 加法 )*
加法   := 乘法 ( ( "+" | "-" ) 乘法 )*
乘法   := 原子 ( ( "*" | "/" ) 原子 )*
原子   := number | bool | string | array | ident | ident "(" args ")"
       | "(" 表达式 ")" | "if" 表达式 "then" 表达式 "else" 表达式
array  := "[" [ 表达式 ( "," 表达式 )* ] "]"
args   := 表达式 ( "," 表达式 )*
```

## 使用示例

### 统一编译入口

```moonbit
let result = compile("let x = 2 + 3", CompileConfig::default())
let value = result.value.to_text()          // "5"
let code = result.code                      // MoonBit 源码
let has_error = result.diagnostics.has_errors()
let optimized = result.optimized
```

`compile()` 同时返回求值结果、生成代码、结构化诊断和优化状态；`quick_eval()`、`quick_codegen()`、`lint()` 与 `source_complexity()` 是基于统一管线的便捷入口。

### 场景一：算术表达式

```moonbit
let result = eval_source("1 + 2 * 3")  // 7
```

### 场景二：变量绑定

```moonbit
let result = eval_source("let x = 5; x + 1")  // 6
```

### 场景三：条件表达式

```moonbit
let result = eval_source("if 1 > 0 then 10 else 20")  // 10
```

### 代码生成

```moonbit
let code = generate_source("let x = 1 + 2")
// fn main() -> Unit {
//   let x = (1 + 2)
// }
// 
```

## 验证

```powershell
bash scripts/verify-version.sh   # moon.mod and source versions agree
moon check                       # 0 errors, 0 warnings
moon test                        # 128 tests passed
bash scripts/verify-codegen.sh   # generated code compiles
bash scripts/verify-lsp.sh       # LSP client integration session
bash scripts/coverage.sh         # coverage summary + HTML report
moon bench --no-parallelize      # 5 native benchmarks
python scripts/mutation_test.py  # mutation score (currently 100%)
```

## 技术深度

1. 递归下降解析，正确处理运算符优先级与括号
2. 静态检查器追踪变量定义，提前发现未定义变量
3. 单一 AST 驱动求值、代码生成、格式化与遍历，展示多后端架构
4. `compile()` 统一入口同时返回 `Value`、`CompileResult.code`、`DiagnosticBag` 与优化状态
5. 类型化值系统支持 Int / Bool / Array / String，并由 `eval_value` 作为正式求值后端
6. 结构化诊断系统区分 Severity、错误码、消息和位置，`from_report()` 保留 Warning / Info / Error 分级
7. `compile()` 只做一次词法扫描，并通过 `parse_tokens()` 复用 token 序列
8. token 边界检查覆盖空源码、未知字符与括号不匹配
9. 常量折叠优化器在 AST 上工作，并通过 `OptimizeStats` 记录优化效果
10. 工厂函数模式解决 MoonBit 枚举可见性问题
11. 类型化求值器支持 Bool/String 字面量、内置函数与自定义函数调用
12. 调用链具备未知函数、参数数量与递归深度三类稳定诊断
13. 代码生成会按需输出内置函数辅助定义，并向 MoonBit 源码映射函数调用
14. 生成代码已通过 MoonBit 编译器验证；优化器采用可组合 pass 管线，支持常量折叠与死绑定消除
15. 数组字面量与类型注解进入 AST、语义、求值、格式化和代码生成全链路
16. `Array[T]` 元素类型与函数返回注解进入全链路；显式注解使用严格兼容，Unknown 不再无条件渗透
17. 模块系统支持 `module` / `import` / `pub`，通过模块图完成依赖解析、环检测与拓扑排序
18. `build_project()` 把多源文件按依赖顺序合并为单一 Program，诊断携带文件来源
19. REPL 会话跨行持久化变量与函数，失败输入隔离，支持 `:help` / `:env` / `:type` / `:clear` / `:quit`
20. 用户自定义 `struct` 类型：声明、构造、字段访问，覆盖类型检查、求值、codegen、格式化与 REPL
21. 泛型函数：`fn name[T](x : T) -> T = x`，支持多类型参数，类型变量贯穿语义与代码生成
22. LSP 语言服务器：JSON-RPC 2.0 帧解析、UTF-8 字节长度、逐帧流式即时响应、文档同步、诊断发布、类型 hover、动态符号补全与真实定义跳转，纯逻辑与 IO 分离

## License

本项目采用 Apache License, Version 2.0。完整许可证正文见 [LICENSE](LICENSE)。

版权声明见 [NOTICE](NOTICE)。第三方代码与资源说明见 [THIRD-PARTY.md](THIRD-PARTY.md)。
