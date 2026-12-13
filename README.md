# mb-dsl-compiler

**A small expression DSL compiler for MoonBit** — 完整的编译器前端管线：词法分析 → 递归下降解析 → AST → 静态检查 → 解释执行 / 代码生成。

## 快速开始

```bash
moon check
moon test
moon run cmd/main -- --help
moon run cmd/main -- eval "1 + 2 * 3" --json
moon run cmd/main -- codegen "let x = 2 + 3; x * 2"
moon run cmd/main -- format "let x=1+2;x"
```

`cmd/main` 是可运行 CLI，支持 `eval`、`check`、`codegen`、`format`、`help`、`version` 命令，支持文本与 JSON 风格输出，并使用语义化退出码：`0` 成功、`1` 编译错误、`2` 参数错误。

## 为什么需要它

MoonBit 生态缺少一个轻量的、可嵌入的表达式 DSL 编译器示例。本项目提供一个从零实现的编译器前端，展示如何把源码字符串经过完整管线转换为可执行结果或目标代码。

## 核心模块

| 模块 | 职责 |
|---|---|
| `token` | 词法单元定义：`TokenKind` 枚举与 `Token` 结构 |
| `tokenizer` | 词法分析：源码字符串 → Token 序列 |
| `ast` | 抽象语法树：`Expr` / `Stmt` 节点与公开构造入口 |
| `parser` | 递归下降解析：`parse_tokens_with_diagnostics()` 提供错误恢复与解析诊断；`parse_tokens()` / `parse()` 保持兼容 |
| `checker` | 兼容旧 API 的基础检查：零字面量与除法提示 |
| `semantic` | 语义类型检查：Int/Bool 规则、未定义变量、除零、分支类型 |
| `source_map` | 语句索引到源码位置的映射 |
| `eval_value` | 类型化求值器；带诊断求值，不再静默吞掉语义错误 |
| `diagnostic` | 结构化诊断：`Severity` / `Diagnostic` / `DiagnosticBag`，`from_report()` 保留分级 |
| `value` | 类型化运行时值：`Int` / `Bool` / `Array` / `String` |
| `eval` | 基于 `Map[String, Int]` 的简单解释器 |
| `eval_value` | 类型化求值器，`compile()` 的求值后端 |
| `builtin` | 内置函数表与数学、数组函数派发 |
| `function` | 函数定义表、调用点与依赖校验 |
| `optimizer` | 常量折叠、表达式简化与优化统计 |
| `formatter` | AST → 规范化源码文本 |
| `visitor` | AST 遍历、统计、变量收集与替换 |
| `codegen` | 代码生成：AST → MoonBit `fn main()` 源码 |
| `compiler` | 统一入口 `compile()`、配置、结果与便捷 API |
| `error_catalog` | 稳定诊断码目录与说明 |
| `diagnostic_render` | 行列定位、源码片段与诊断渲染 |
| `cli` | 命令解析、输出格式、CLI 执行状态与结果渲染 |

## 文档

- [架构设计](docs/architecture.md)
- [语言规范 v1](docs/language-spec-v1.md)
- [诊断码目录](docs/error-codes.md)

## 语言语法

```
程序   := 语句 ( ";" 语句 )*
语句   := "let" ident "=" 表达式 | 表达式
表达式 := 比较
比较   := 加法 ( ( ">" | "<" ) 加法 )*
加法   := 乘法 ( ( "+" | "-" ) 乘法 )*
乘法   := 原子 ( ( "*" | "/" ) 原子 )*
原子   := number | ident | "(" 表达式 ")" | "if" 表达式 "then" 表达式 "else" 表达式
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
moon check   # 0 errors, 0 warnings
moon test    # 25 tests passed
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

## License

本项目采用 Apache License, Version 2.0。完整许可证正文见 [LICENSE](LICENSE)。

版权声明见 [NOTICE](NOTICE)。第三方代码与资源说明见 [THIRD-PARTY.md](THIRD-PARTY.md)。
