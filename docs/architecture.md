# mb-dsl-compiler 架构设计书

> 本文档是 `mb-dsl-compiler` 的正式架构说明，面向两类读者：
>
> - **评审视角**：说明项目定位、MVP 闭环、技术深度、差异化与验证证据。
> - **开发者视角**：说明模块边界、数据流、关键数据结构、设计决策、扩展点与已知边界。
>
> 本文档以当前仓库实现为准，不修改 README、示例、测试或源码。

---

# 第一部分：评审视角

## 1. 项目定位

`mb-dsl-compiler` 是一个面向 MoonBit 生态的**小型表达式 DSL 编译器前端**。它将源码字符串经过完整前端管线，转换为：

1. 可执行求值结果；
2. MoonBit 源码骨架；
3. 结构化诊断信息。

项目边界是“编译器前端”，不包含独立 CLI、REPL、文件构建系统或完整后端编译链。

适用场景包括：

- 配置表达式求值；
- 规则表达式判断；
- 模板/教学示例；
- 嵌入式 DSL 编译器前端参考实现。

## 2. 项目目标与核心承诺

项目申报书承诺的核心链路是：

```text
源码 → 词法分析 → 递归下降解析 → AST → 静态检查 → 解释执行 / MoonBit 代码生成
```

当前实现已经形成完整闭环，统一入口为：

```text
compile(src, config) -> CompileResult
```

`CompileResult` 同时返回：

- `value : Value`：求值结果；
- `code : String`：生成的 MoonBit 源码；
- `diagnostics : DiagnosticBag`：结构化诊断；
- `optimized : Bool`：是否实际发生优化。

因此，项目不是只展示 tokenizer、parser 或 evaluator 的模块集合，而是提供了从源码到结果、代码和诊断的完整编译器前端管线。

## 3. MVP 闭环

### 3.1 统一入口

MVP 闭环建立在 `compiler.mbt` 的 `compile()` 上：

```text
源码字符串
  → tokenize
  → parse
  → check
  → from_report / DiagnosticBag
  → optimize（按配置）
  → eval_value_stmts
  → generate
  → CompileResult
```

调用方只需要提供一个源码字符串和编译配置，即可获得完整结果。

### 3.2 可观察输出

一次 `compile()` 调用产生的可观察结果包括：

| 输出 | 含义 | 示例 |
|---|---|---|
| `value` | 类型化求值结果 | `5` |
| `code` | 生成的 MoonBit 源码 | `fn main() -> Unit { ... }` |
| `diagnostics` | 静态检查/错误信息 | 未定义变量诊断 |
| `optimized` | 是否发生常量折叠 | `true` / `false` |
| `success()` | 是否存在 Error 级诊断 | `true` / `false` |

### 3.3 三个完整场景

项目提供三个可运行场景，均由端到端测试覆盖：

#### 场景一：算术表达式

```text
1 + 2 * 3        → 7
(1 + 2) * 3      → 9
10 - 4 / 2       → 8
```

覆盖运算符优先级、括号和整数运算。

#### 场景二：变量绑定与多语句

```text
let x = 5; x + 1           → 6
let a = 2; let b = 3; a * b → 6
```

覆盖 `let` 绑定、顺序执行和环境查找。

#### 场景三：条件表达式

```text
if 1 > 0 then 10 else 20 → 10
if 1 < 0 then 10 else 20 → 20
```

覆盖比较运算和条件分支。

### 3.4 附加能力

除三个核心场景外，项目还提供：

- 静态检查：未定义变量、除零相关提示；
- 代码生成：生成 MoonBit `fn main()` 源码骨架；
- 类型化值系统：Int / Bool / Array / String；
- 内置函数库；
- 常量折叠优化；
- AST 格式化；
- AST 遍历、统计和变量收集；
- 函数定义表与依赖校验。

## 4. 技术深度与差异化

本项目的差异化不在于 DSL 语法规模，而在于**完整前端管线的工程化组织**。

### 4.1 递归下降解析

`parser.mbt` 按优先级分层解析：

```text
parse_expr  → 比较运算
parse_add   → 加减
parse_term  → 乘除
parse_primary → 数字 / 布尔 / 变量 / 括号 / if 表达式
```

能正确处理优先级、结合性和括号。

### 4.2 单一 AST，多后端

`ast.mbt` 定义统一 AST，多个后端共享同一份结构：

```text
AST
 ├─ checker        → CheckReport
 ├─ optimizer      → 优化后的 AST
 ├─ eval / eval_value → Value
 ├─ codegen        → MoonBit 源码
 ├─ formatter      → 规范源码文本
 └─ visitor        → 统计 / 变量收集 / 替换
```

这体现真实编译器前端常见的多后端设计。

### 4.3 检查与执行分离

静态检查在求值之前运行，并可通过 `CompileConfig` 控制是否进入诊断包：

- `default()`：启用检查和优化；
- `check_only()`：只检查，不优化；
- `fast()`：不将检查报告加入诊断包，也不优化。

### 4.4 类型化值系统

`value.mbt` / `eval_value.mbt` 提供比原始 Int 求值更完整的运行时值模型：

```text
IntVal
BoolVal
ArrayVal
StringVal
```

`CompileResult.value` 使用的是类型化值后端，而不是早期 Int 后端。

### 4.5 优化与诊断

- `optimizer.mbt` 在 AST 上做常量折叠与简化；
- `diagnostic.mbt` 提供 `Severity / Diagnostic / DiagnosticBag`；
- `from_report()` 把静态检查结果桥接到统一诊断包。

## 5. 验证证据

当前仓库验证状态：

```text
moon check: 0 errors, 0 warnings
moon test:  25 tests passed, 0 failed
```

测试覆盖：

| 层次 | 覆盖内容 |
|---|---|
| 词法 | 数字、标识符、运算符、关键字 |
| 场景 | 算术、变量绑定、条件表达式 |
| 静态检查 | 未定义变量 |
| 代码生成 | `fn main()` 骨架 |
| 完整入口 | `compile()` 的 success / value / code / quick_eval / lint / source_complexity |
| 值系统 | Int / Bool / Array / String、相等比较 |
| 内置函数 | 数学与数组函数 |
| 诊断 | DiagnosticBag 收集与查询，Warning / Info / Error 分级桥接 |
| token 边界 | 空源码、未知字符、未闭合/多余右括号 |
| 优化 | 常量折叠 |
| 类型化求值 | Value 结果 |
| 函数表 | 定义与查询 |
| 格式化 | 规范化输出 |
| AST 遍历 | 统计、变量收集、替换 |
| 端到端 | `compile()` 三场景、配置、诊断与优化状态测试 |

## 6. 与申报书承诺的对应关系

| 申报承诺 | 当前实现 |
|---|---|
| 源码字符串到执行结果 | `eval_source`、`compile().value` |
| 词法分析 | `tokenizer.mbt` |
| 递归下降解析 | `parser.mbt` |
| AST | `ast.mbt` |
| 静态检查 | `checker.mbt` |
| 除零保护/检查 | `checker.mbt` 中的除零提示 |
| 解释执行 | `eval.mbt` |
| 类型化求值 | `eval_value.mbt` |
| MoonBit 代码生成 | `codegen.mbt` |
| 诊断系统 | `diagnostic.mbt` |
| 优化器 | `optimizer.mbt` |
| 多后端架构 | evaluator / codegen / formatter / visitor |
| 完整管线 | `compiler.mbt::compile()` |

当前实现覆盖并超出了申报书中的基础承诺。

---

# 第二部分：开发者视角

## 7. 总体架构图

### 7.1 `compile()` 主控制流

```text
compile(src, config)
│
├─1 DiagnosticBag::new() ─────────────────────────────────────────┐
│   （从 compile() 开始时创建，最终进入 CompileResult）            │
│                                                                │
├─2 tokenize(src) → Array[Token]                                 │
│   ├─ 无有效 token ? → E000 empty source                        │
│   │       → CompileResult(Value::int(0), "", diagnostics, false) ←──┘
│   ├─ token 边界校验 → E002 unknown character / E003 parenthesis │
│   │       → 加入 DiagnosticBag ───────────────────────────────┤
│   └─ 否 → 继续                                                 │
│                                                                │
├─3 parse_tokens(tokens) → Array[Stmt]                           │
│                                                                │
├─4 check(stmts) → CheckReport                                   │
│                                                                │
├─5 config.do_check ?                                            │
│   ├─ 是 → from_report(report) → 加入 DiagnosticBag ────────────┤
│   └─ 否 → 丢弃 CheckReport                                      │
│                                                                │
├─6 config.do_optimize && !diagnostics.has_errors() ?            │
│   ├─ 是 → optimize(stmts) → final_stmts + stats                 │
│   │       └─ stats.folded / simplified → did_optimize          │
│   └─ 否 → final_stmts = stmts, did_optimize = false            │
│                                                                │
├─7 eval_value_stmts(final_stmts) → Value ────────────────────────┐
│                                                                │
├─8 generate(final_stmts) → MoonBit Source ───────────────────────┤
│                                                                │
└─9 CompileResult::new(value, code, diagnostics, did_optimize) ←──┘
    │
    ├─ value = Value
    ├─ code = MoonBit Source
    ├─ diagnostics = DiagnosticBag
    └─ optimized = did_optimize
```

### 7.2 AST 多后端关系

```text
Array[Stmt]
│
├─ checker      → CheckReport →（config.do_check）from_report() → DiagnosticBag
├─ optimizer    → final_stmts + stats → did_optimize
├─ eval_value   → Value
├─ codegen      → MoonBit Source
├─ formatter    → 规范化源码文本
├─ visitor      → 统计 / 变量收集 / 替换
└─ eval         → Int 求值
```

说明：

- `compile()` 只调用一次 `tokenize(src)`，并把 token 序列直接传给 `parse_tokens(tokens)`。
- `parse(src)` 保留为便捷包装函数，内部执行 `tokenize(src)` 后再调用 `parse_tokens(tokens)`；它不参与 `compile()` 主路径。
- `DiagnosticBag` 在 `compile()` 开始时创建，无论 `config.do_check` 是否为 true，最终都会进入 `CompileResult`。
- `eval_value_stmts(final_stmts)` 与 `generate(final_stmts)` 在上图中按步骤 7、8 依次调用，二者都消费同一份 `final_stmts`。
- `formatter`、`visitor`、`eval` 是共享 AST 的辅助后端，当前不参与 `compile()` 主路径。

## 8. `compile()` 详细数据流

`compile(src, config)` 的执行顺序如下：

1. 创建空 `DiagnosticBag`。
2. 调用 `tokenize(src)`，并对 token 序列做边界校验。
   - 若没有有效 token，记录 `E000 empty source` 并提前返回。
   - tokenizer 总会追加 `Eof`，因此判断依据是“是否存在非 `Eof` 或带文本的 token”，而不是数组长度是否为 0。
   - 未知字符记录 `E002 unknown character`；括号不匹配记录 `E003 unmatched/unclosed parenthesis`。
3. 调用 `parse_tokens(tokens)` 得到 `Array[Stmt]`。
   - `parse(src)` 保留为便捷包装函数；`compile()` 不再重复扫描源码。
4. 无条件调用 `check(stmts)`，得到 `CheckReport`。
5. 若 `config.do_check == true`：
   - 通过 `from_report(report)` 把检查消息加入 `DiagnosticBag`；
   - `warning:` 映射为 `W001 Warning`，`note:` 映射为 `I001 Info`，其余消息映射为 `E001 Error`；
   - Warning / Info 不阻塞成功判定和优化门禁。
6. 若 `config.do_optimize == true` 且当前没有 Error 级诊断：
   - 调用 `optimize(stmts)`；
   - 根据 `OptimizeStats.folded / simplified` 设置 `optimized`。
7. 调用 `eval_value_stmts(final_stmts)` 得到 `Value`。
8. 调用 `generate(final_stmts)` 得到 MoonBit 源码字符串。
9. 返回 `CompileResult`。

## 9. 配置与便捷入口

### 9.1 `CompileConfig`

| 工厂函数 | `do_optimize` | `do_check` | 语义 |
|---|---:|---:|---|
| `default()` | true | true | 正式完整管线 |
| `fast()` | false | false | 不优化，检查报告不进入诊断包 |
| `check_only()` | false | true | 只启用诊断，不优化 |

注意：`fast()` 并不会跳过 `check()`、`eval_value_stmts()` 或 `generate()`，它只是不将检查结果写入诊断包，并关闭优化。

### 9.2 便捷入口

| 入口 | 实现 | 说明 |
|---|---|---|
| `quick_eval(src)` | `compile(src, fast()).value` | 快速求值 |
| `quick_codegen(src)` | `compile(src, fast()).code` | 快速代码生成 |
| `lint(src)` | `parse(src)` + `from_report(check(...))` | 只做检查并输出诊断 |
| `source_complexity(src)` | `tokenize(src).length() + parse(src).length()` | 统计 token 数 + 语句数 |

### 9.3 `CompileStage`

`CompileStage` 当前提供阶段枚举和 `name()` 文本映射，但未参与 `compile()` 的控制流。它属于公开 API 的展示层，不是编译调度状态机。

## 10. 模块分工表

| 模块 | 职责 |
|---|---|
| `token.mbt` | 定义 `TokenKind`、`Token` 与公开工厂函数 |
| `tokenizer.mbt` | 字符扫描：源码字符串 → `Array[Token]`，末尾追加 `Eof` |
| `ast.mbt` | 定义 `Expr` / `Stmt` AST 及公开构造入口 |
| `parser.mbt` | 递归下降解析：`parse_tokens()` 消费 Token 序列；`parse(src)` 是 `tokenize + parse_tokens` 的包装 |
| `checker.mbt` | 静态检查：未定义变量、零字面量提示、除法提示；输出 `CheckReport` |
| `diagnostic.mbt` | `Severity` / `Diagnostic` / `DiagnosticBag`；`from_report()` 桥接检查结果 |
| `value.mbt` | 运行时类型化值系统：`ValueKind` / `Value` 及转换与比较 |
| `eval.mbt` | 基于 `Map[String, Int]` 的简单 Int 解释器 |
| `eval_value.mbt` | 基于 `ValueEnv` 的类型化求值器，是 `compile()` 使用的求值后端 |
| `builtin.mbt` | `BuiltinTable`、一元/二元函数派发、数学与数组内置函数 |
| `function.mbt` | `FunctionDef` / `FunctionTable` / `CallSite` 与依赖校验；当前未接入 `compile()` |
| `optimizer.mbt` | 常量折叠、表达式简化、`OptimizeStats` 与节点计数 |
| `formatter.mbt` | AST → 规范化源码文本，`FormatOptions` 控制缩进与紧凑模式 |
| `visitor.mbt` | AST 遍历、统计、变量收集、替换、深度与常量判断 |
| `codegen.mbt` | AST → MoonBit `fn main() -> Unit` 源码骨架 |
| `compiler.mbt` | 统一编译入口、配置、结果和便捷 API |

## 11. 关键数据结构

### 11.1 AST

```text
Expr
 ├─ Num(Int)
 ├─ BoolLit(Bool)
 ├─ Var(String)
 ├─ Binary(String, Expr, Expr)
 ├─ Compare(String, Expr, Expr)
 └─ If(Expr, Expr, Expr)

Stmt
 ├─ Let(String, Expr)
 └─ ExprStmt(Expr)
```

### 11.2 Token

```text
Token { kind : TokenKind, text : String }
```

`TokenKind` 包含数字、标识符、关键字、运算符和 `Eof`。

### 11.3 诊断

```text
Severity { Error | Warning | Info }

Diagnostic {
  severity : Severity
  code : String
  message : String
  position : Int
}

DiagnosticBag { items : Array[Diagnostic] }
```

### 11.4 值系统

```text
ValueKind { IntType | BoolType | ArrayType | StringType }

Value
 ├─ IntVal(Int)
 ├─ BoolVal(Bool)
 ├─ ArrayVal(Array[Value])
 └─ StringVal(String)
```

### 11.5 编译配置与结果

```text
CompileConfig {
  do_optimize : Bool
  do_check : Bool
}

CompileResult {
  value : Value
  code : String
  diagnostics : DiagnosticBag
  optimized : Bool
}
```

`CompileResult.success()` 定义为“不存在 Error 级诊断”。

## 12. 核心设计决策

### 12.1 为什么用工厂函数？

MoonBit 中公开枚举变体在包外构造存在可见性限制，因此 `TokenKind::number()`、`Expr::num()` 等工厂函数提供稳定的公开构造入口。

### 12.2 为什么用 `let _ =`？

MoonBit 不允许隐式丢弃非空返回值。解析器中调用 `advance()` / `eat()` 等函数后，如结果不再使用，需要显式 `let _ = ...`。

### 12.3 为什么解释器与代码生成器分离？

同一 AST 可以驱动不同输出：

- `eval` / `eval_value`：求值；
- `codegen`：生成源码；
- `formatter`：格式化源码；
- `visitor`：统计和变换。

这是 compiler frontend 中典型的多后端组织方式。

### 12.4 为什么 `compile()` 使用 `eval_value_stmts()`？

早期 `eval.mbt` 只支持 Int；`compile()` 的正式入口需要承载更完整的结果类型，因此采用 `eval_value_stmts()`，输出 `Value` 而不是 `Int`。

### 12.5 为什么优化有门禁？

只有在：

```text
config.do_optimize == true && diagnostics.has_errors() == false
```

时才执行优化。这样可避免在静态检查已经失败的输入上继续做语义变换。

## 13. 扩展点

### 13.1 新增语法

新增语法需要同步修改：

1. `token.mbt`：新 token 类型；
2. `tokenizer.mbt`：识别新 token；
3. `ast.mbt`：新增 AST 节点；
4. `parser.mbt`：解析新语法；
5. `checker.mbt`：静态检查；
6. `eval_value.mbt` / `eval.mbt`：求值；
7. `codegen.mbt`：代码生成；
8. `formatter.mbt`：格式化；
9. `visitor.mbt`：遍历与统计。

### 13.2 新增内置函数

在 `builtin.mbt` 中：

1. 将函数名加入 `BuiltinTable`；
2. 扩展一元或二元派发逻辑；
3. 补充对应测试。

### 13.3 新增后端

新增后端时只需从 `Array[Stmt]` 出发实现新的转换函数，例如：

```text
AST → JSON
AST → 字节码
AST → 文档
```

无需改变 parser 或 checker。

### 13.4 接入函数模块

`function.mbt` 已经提供函数表与依赖校验，但尚未接入 `compile()`。后续可在以下位置集成：

1. parser：解析函数定义；
2. checker：校验函数调用；
3. eval_value：执行函数调用；
4. optimizer：函数体内常量折叠；
5. codegen：生成函数定义。

## 14. 已知边界与后续演进

当前实现存在以下工程边界：

1. **DSL 语法不含数组/字符串字面量**：值系统支持 Array / String，但源语言语法目前未开放对应字面量。
2. **函数模块未接入 `compile()`**：`function.mbt` 可独立使用，但不在统一管线中生效。
3. **`quick_*` 并非真正跳过所有阶段**：它只关闭检查报告入包和优化，仍执行检查、求值和生成。
4. **`CompileStage` 不控制流程**：它只是阶段枚举和文本映射。
5. **边界诊断仍以 token 级为主**：未知字符和括号不匹配会被记录为诊断，但 parser 尚无完整错误恢复机制。
6. **没有 CLI / REPL**：项目目前是库 API，不提供命令行入口。

后续演进建议：

- 将 `function.mbt` 接入统一管线；
- 增加数组/字符串字面量语法；
- 增加 parser 级错误恢复，实现连续报错与位置恢复；
- 根据真实需求决定是否增加 CLI/REPL。

## 15. 实施落地路线图

本节把前述架构设计转化为可执行顺序，用于指导项目收尾、验证和后续演进。落地原则是：**先保证 `compile()` 主路径稳定、文档与测试口径一致，再处理工程加固，最后再考虑能力扩展**。

### 15.1 P0：交付闭环（必做）

P0 的目标是让项目在评审展示、开发者接手和最终提交时都能形成清晰闭环。

| 任务 | 落地动作 | 验收标准 |
|---|---|---|
| 统一架构图与主流程 | 以 `compile()` 的真实执行顺序为准，明确 tokenize、parse、check、optimize、eval、generate 与 `CompileResult` 的关系 | 第 7 节架构图与第 8 节数据流不冲突；辅助后端不误画成 `compile()` 主路径 |
| 同步对外口径 | 更新 README 的测试数量、模块表和 `compile()` 使用说明；示例至少展示一次统一入口 | README、架构文档、测试结果三者口径一致 |
| 补充端到端测试 | 覆盖算术、变量绑定、条件表达式、未定义变量诊断、优化开关、`value` / `code` / `diagnostics` 输出 | `compile()` 的输入到输出链路有直接测试，不只测单个模块 |
| 最终验证 | 运行 `moon check` 与 `moon test`，检查工作区只包含预期改动 | `0 errors, 0 warnings`；全部测试通过；无无关文件修改 |

P0 阶段不建议引入大语法特性。这个阶段的核心不是“加功能”，而是让当前架构闭环稳定、可展示、可验证。

### 15.2 P1：工程加固（已完成）

P1 已完成以下工程加固：

1. **消除重复词法扫描**

   `parser.mbt` 新增 `parse_tokens(tokens)`，`compile()` 只在入口处调用一次 `tokenize(src)`，随后把 token 序列直接交给 parser：

   ```text
   compile(src)
     → tokenize(src) 一次
     → token 边界校验
     → parse_tokens(tokens)
     → 后续检查 / 优化 / 求值 / 生成
   ```

   `parse(src)` 保留为 `tokenize + parse_tokens` 的便捷包装函数，兼容既有调用方式。

2. **保留诊断级别**

   `from_report()` 不再把所有检查消息升级为 Error，而是按前缀映射：

   - `warning:` → `W001 Warning`
   - `note:` → `I001 Info`
   - 其他消息 → `E001 Error`

   `CompileResult.success()` 仍只根据 Error 级诊断判断，因此 Warning / Info 不再阻塞编译成功与优化门禁。

3. **补充 token 边界诊断**

   `compile()` 在 token 层记录：

   - `E000 empty source`：源码没有有效 token；
   - `E002 unknown character`：出现未知字符；
   - `E003 unmatched/unclosed parenthesis`：括号不匹配或未闭合。

4. **明确 `CompileStage` 定位**

   `CompileStage` 明确保留为展示层和文本映射工具，不参与 `compile()` 控制流；已有测试覆盖其 `name()` 行为。

5. **补强边界输入测试**

   已覆盖空源码、未知字符、未闭合括号、多余右括号、`parse_tokens()` 复用、Warning / Info / Error 分级桥接等场景。

P1 验收结果：`moon check` 通过，`moon test` 为 `25 passed, 0 failed`。

### 15.3 P2：能力扩展（后续）

P2 的目标是在主路径稳定后扩展语言能力。以下任务有明确价值，但会牵动多个模块，不建议在临近提交时集中引入。

| 扩展项 | 涉及模块 | 建议时机 |
|---|---|---|
| 接入 `function.mbt` | `parser.mbt`、`checker.mbt`、`eval_value.mbt`、`optimizer.mbt`、`codegen.mbt` | P0 / P1 完成后 |
| 增加数组/字符串字面量 | `token.mbt`、`tokenizer.mbt`、`ast.mbt`、`parser.mbt`、`eval_value.mbt`、`value.mbt`、`codegen.mbt` | 有真实用例后 |
| 增加错误恢复 | `parser.mbt`、`checker.mbt`、`diagnostic.mbt` | 需要连续报错体验时 |
| 增加 CLI / REPL | 新 CLI 层、`compiler.mbt` | 有明确演示需求后 |

其中，`function.mbt` 是最值得优先扩展的能力，因为它已经具备函数表与依赖校验基础，接入后可以显著提升“编译器前端”的完整度；但它同时会影响解析、检查、求值和代码生成，必须在端到端测试稳定后再推进。

### 15.4 统一验收清单

任何新增语法、后端或管线改动，都应通过以下检查：

1. `moon check` 为 `0 errors, 0 warnings`；
2. `moon test` 全部通过；
3. `compile()` 至少验证 `value`、`code`、`diagnostics`、`optimized` 四类输出；
4. 新增语法必须同步 tokenizer、AST、parser、checker、eval / eval_value、codegen；
5. 若新增格式化需求，必须同步 `formatter.mbt`；
6. 若涉及 AST 统计或变换，必须同步 `visitor.mbt`；
7. 若影响性能或语义，必须同步 `optimizer.mbt`；
8. README、示例和架构文档中的功能描述与测试结果保持一致。

这条清单可以避免“某个模块支持了新能力，但 `compile()` 主路径没有真正生效”的问题。

## 16. 总结

`mb-dsl-compiler` 的核心架构是：

```text
单一 AST + 多后端 + 可配置管线 + 统一 CompileResult
```

它已经具备完整编译器前端 MVP：

- 有统一入口；
- 有真实输出；
- 有结构化诊断；
- 有优化；
- 有类型化求值；
- 有代码生成；
- 有端到端测试。

当前架构既能支撑赛事评审中的完整性展示，也能作为后续扩展为更完整 DSL 工具链的基础。第 15 节给出的实施落地路线图进一步明确了交付闭环、工程加固和能力扩展的优先级，可作为后续开发与验收的行动依据。
