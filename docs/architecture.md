# mb-dsl-compiler 架构设计书

本文档描述 `mb-dsl-compiler` 当前仓库的真实实现，面向评审者、贡献者和调用方。项目定位是**可嵌入 MoonBit 生态的小型 DSL 编译器前端与工具链原型**，不是完整通用编译器或独立产品。

---

## 1. 项目定位

`mb-dsl-compiler` 将 DSL 源码字符串经过完整前端管线，转换为：

1. 类型化求值结果 `Value`；
2. 可编译的 MoonBit 源码；
3. 结构化诊断 `DiagnosticBag`；
4. 优化状态与统计。

当前版本为 `0.9.1`。模块版本、CLI、REPL 与 LSP 的 serverInfo 由 `version.mbt` 共同提供，并由 `scripts/verify-version.sh` 校验。

### 1.1 适用场景

- 配置表达式求值；
- 规则表达式判断；
- 教学与编译器前端参考实现；
- MoonBit 生态中的嵌入式 DSL 原型。

### 1.2 明确边界

当前不是：

- 通用编程语言编译器；
- 带包管理与可见性强制的完整模块系统；
- 带完整符号解析与增量同步的 LSP 后端（已有基础 LSP 与 REPL）；
- 生成原生二进制或 wasm 产物的完整后端。

---

## 2. 核心闭环

统一入口：

```text
compile(src, config) -> CompileResult
```

`CompileResult` 返回：

- `value : Value`
- `code : String`
- `diagnostics : DiagnosticBag`
- `optimized : Bool`
- `success() -> Bool`

完整管线：

```text
源码字符串
  → tokenize
  → token 边界校验
  → parse_tokens_with_diagnostics
  → semantic_check
  → check
  → diagnostics.merge
  → optimize_with_passes
  → eval_value_stmts_with_functions
  → generate
  → CompileResult
```

多文件入口：

```text
build_project(sources, entry, config) -> ProjectResult
  → build_module_graph：解析每个源文件、重名检查、导入检查、环检测、拓扑排序
  → merge_program：按依赖优先顺序合并语句与导出信息
  → compile_program：复用上述统一管线
  → ProjectResult { result : CompileResult, graph : ModuleGraph }
```

`compile()` 与 `compile_program()` 共享同一后端管线；前者从源码字符串起步，后者从已解析的 `Program` 起步。

### 2.1 编译配置

`CompileConfig` 控制检查与优化：

| 工厂函数 | check | optimize | passes |
|---|---:|---:|---|
| `default()` | 是 | 是 | 默认 pass 序列 |
| `fast()` | 否 | 否 | 无 |
| `check_only()` | 是 | 否 | 无 |
| `optimize_only()` | 否 | 是 | 默认 pass 序列 |
| `with_passes(passes)` | 是 | 是 | 自定义序列 |

默认优化序列：

1. `constant-folding`：保类型常量折叠，递归折叠调用与数组元素中的子表达式；
2. `dead-let-elimination`：删除后续不再使用的 `let`，但保留作为程序最终值的绑定。

`OptimizeStats` 分别统计 `folded`、`simplified`、`eliminated`，并提供 `changed()`、`total()`、`merge()`。

---

## 3. 语言能力

### 3.1 字面量

- 整数：`1`、`42`
- 布尔：`true`、`false`
- 字符串：`"hello"`，支持 `\n`、`\t`、`\"`、`\\`
- 数组：`[1, 2, 3]`

### 3.2 语句与表达式

```text
程序   := [ "module" ident ";" ] [ "import" ident ";" ]* 语句 ( ";" 语句 )*
语句   := [ "pub" ] "let" ident [ ":" type ] "=" 表达式
       | [ "pub" ] "fn" ident [ "[" typeparams "]" ] "(" params ")" [ "->" type ] "=" 表达式
       | [ "pub" ] "struct" ident "{" fields "}"
       | 表达式
params := ident [ ":" type ] ( "," ident [ ":" type ] )*
fields := ident [ ":" type ] ( "," ident [ ":" type ] )*
typeparams := ident ( "," ident )*
type   := "Int" | "Bool" | "String" | "Array" | "Array[" type "]" | ident
type   := "Int" | "Bool" | "String" | "Array" | "Array[" type "]"

表达式 := 比较
比较   := 加法 ( ( ">" | "<" ) 加法 )*
加法   := 乘法 ( ( "+" | "-" ) 乘法 )*
乘法   := 原子 ( ( "*" | "/" ) 原子 )*
原子   := number | bool | string | array | ident
       | ident "(" args ")"
       | "(" 表达式 ")"
       | "if" 表达式 "then" 表达式 "else" 表达式
```

### 3.3 类型规则

| 表达式 | 类型 |
|---|---|
| 数字、算术 | `Int` |
| 布尔、比较 | `Bool` |
| 字符串 | `String` |
| 数组 | `Array[T]`，元素类型必须兼容；空数组为 `Array[Unknown]` |
| `if` | 条件必须 `Bool`，分支类型必须兼容 |
| `let x : T = e` | `e` 必须兼容 `T` |
| 函数调用 | 参数数量和类型必须匹配函数签名 |

类型注解支持 `Int` / `Bool` / `String` / `Array[T]`。`Array` 等价于元素类型未知的 `Array[T]`，支持 `Array[Int]`、`Array[String]` 与嵌套数组。显式注解使用严格兼容规则，`Unknown` 不再无条件匹配任意声明类型。

### 3.4 内置函数

内置函数表包含：

- `abs`
- `max`
- `min`
- `sum`
- `sum_array`
- `len`
- `first`
- `last`

`sum_array([1, 2, 3])` 返回 `6`；`len` 支持字符串和数组。

---

## 4. 模块结构

| 模块 | 职责 |
|---|---|
| `token.mbt` | `TokenKind` / `Token` 与工厂函数 |
| `tokenizer.mbt` | 源码 → Token 序列，识别字符串转义、数组括号、冒号 |
| `ast.mbt` | `Expr` / `Stmt` / `TypeAnn` / `Param` / `Program` |
| `token.mbt` | `TokenKind` / `Token`，含 `module` / `import` / `pub` / `struct` 关键字 |
| `parser.mbt` | 递归下降解析、错误恢复、类型注解、模块与结构声明解析 |
| `module.mbt` | 源文件、模块图、依赖检查、环检测、拓扑排序与合并 |
| `checker.mbt` | 兼容旧 API 的基础检查：`CheckReport` |
| `semantic.mbt` | 类型规则、函数签名、注解校验、数组元素一致性 |
| `source_map.mbt` | 语句索引到源码位置的映射 |
| `diagnostic.mbt` | `Severity` / `Diagnostic` / `DiagnosticBag`，诊断可携带文件来源 |
| `diagnostic_render.mbt` | 行列定位、源码上下文、诊断渲染 |
| `error_catalog.mbt` | 稳定诊断码目录 |
| `value.mbt` | `Int` / `Bool` / `Array` / `String` 运行时值 |
| `eval.mbt` | 旧版 Int 解释器，保留兼容 |
| `eval_value.mbt` | 类型化求值主后端，支持数组、函数、内置函数与递归深度保护 |
| `builtin.mbt` | 内置函数注册表与派发 |
| `function.mbt` | 函数定义表、调用收集、依赖校验 |
| `optimizer.mbt` | 可组合优化 pass 管线 |
| `formatter.mbt` | AST → 规范化源码文本 |
| `codegen.mbt` | AST → 可编译 MoonBit 源码 |
| `visitor.mbt` | AST 遍历、统计、变量收集、替换、调用检测 |
| `cli.mbt` | 命令解析、输出格式、退出状态 |
| `repl.mbt` | 交互式会话：持久环境、逐行求值、命令解析与结果渲染 |
| `jsonrpc.mbt` | JSON-RPC 2.0：请求解析、响应构造、标准错误码、帧解析与 UTF-8 字节长度 |
| `lsp.mbt` | LSP 服务器：生命周期、文档管理、诊断、hover、动态补全与真实定义跳转 |
| `lsp_symbols.mbt` | 静态符号表：AST 提取变量/函数/struct/字段声明位置与详情 |
| `compiler.mbt` | 统一入口 `compile()` / `compile_program()` / `build_project()`、配置、结果与便捷 API |
| `cmd/main` | 可执行 CLI |

---

## 5. 关键数据结构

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
 └─ Call(String, Array[Expr])

Stmt
 ├─ Let(String, TypeAnn, Expr)
 ├─ ExprStmt(Expr)
 ├─ FunctionDefinition(String, Array[String], Array[Param], TypeAnn, Expr)
 └─ StructDefinition(String, Array[Param])

Expr (节选新增)
 ├─ StructLit(String, Array[(String, Expr)])
 └─ FieldAccess(Expr, String)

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

### 5.2 诊断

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

诊断码范围：

- `E000` - `E003`：源码与 token 级错误；
- `E010` - `E024`：语法、类型注解、数组括号、调用与返回注解错误；
- `E025` - `E027`：`pub` 位置与模块/导入名称语法错误；
- `E030` - `E033`：重名模块、未知导入、循环依赖与入口缺失；
- `E034` - `E037`：struct 语法、未知结构体、未知字段与非法字段访问；
- `E038`：泛型类型参数语法错误；
- `E101` - `E106`：类型与运算错误；
- `W001` / `I001`：非阻断提示；
- `ECLI`：命令行参数错误；
- `E999`：未分类内部诊断。

### 5.3 值系统

```text
ValueKind { IntType | BoolType | ArrayType | StringType }

Value
 ├─ IntVal(Int)
 ├─ BoolVal(Bool)
 ├─ ArrayVal(Array[Value])
 └─ StringVal(String)
```

### 5.4 编译配置与结果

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

---

## 6. CLI 契约

命令：

```text
eval     求值，默认命令
check    运行完整检查
codegen  输出生成的 MoonBit 源码
format   输出规范化源码
build    编译目录中的多模块源码，[entry] 默认 main
repl     启动交互式会话（变量/函数跨行持久）
help     帮助
version  版本
```

选项：

```text
--no-check
--no-optimize
--json
--text
```

退出码：

| 退出码 | 含义 |
|---:|---|
| 0 | 成功 |
| 1 | 编译或诊断错误 |
| 2 | 命令行参数错误 |

示例：

```text
moon run cmd/main -- eval "sum_array([1, 2, 3])"
moon run cmd/main -- eval "let xs : Array[String] = [\"a\", \"b\"]; first(xs)"
moon run cmd/main -- eval "fn add(x : Int, y : Int) -> Int = x + y; add(1, 2)"
moon run cmd/main -- codegen "fn add(x : Int, y : Int) -> Int = x + y; add(1, 2)"
moon run cmd/main -- format "[1,2]"
moon run cmd/main -- build ./examples/modules main
moon run cmd/main -- repl
```

---

## 7. 代码生成

代码生成器只输出实际使用到的内置函数辅助定义，避免未使用函数警告。

例如：

```text
sum_array([1, 2, 3])
```

生成：

```text
fn mb_sum_array(v : Array[Int]) -> Int { ... }

fn main() -> Unit {
  let _ = mb_sum_array([1, 2, 3])
}
```

`len` 根据轻量类型推断选择 `mb_len_string` 或泛型 `mb_len_generic`；`first` / `last` 使用泛型辅助函数。类型注解会映射到 MoonBit 类型，例如 `Array[String]` → `Array[String]`，返回注解会写入生成函数签名。

生成代码的可编译性通过 `scripts/verify-codegen.sh` 在 CI 中验证。

---

## 8. 验证体系

当前验证命令：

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

测试层次：

| 层次 | 覆盖内容 |
|---|---|
| 词法 | 数字、标识符、关键字、字符串转义、数组括号、冒号 |
| 解析 | 运算符优先级、if、函数、类型注解、数组、错误恢复 |
| 诊断 | 错误码、行列位置、源码上下文、诊断合并 |
| 语义 | 类型规则、调用签名、注解校验、数组元素一致性 |
| 求值 | Int / Bool / String / Array、内置函数、自定义函数、深度保护 |
| 优化 | 常量折叠、保类型折叠、死绑定消除、自定义 pass 序列 |
| 格式化 | 紧凑/默认模式、字符串转义、数组、函数、类型注解 |
| 代码生成 | 按需 helper、类型注解、可编译生成代码 |
| 模块系统 | `Program` 解析、模块图、重名/未知导入/环诊断、拓扑排序、多文件合并编译 |
| 类型系统 | struct 声明/构造/字段访问、泛型函数与类型变量、类型注解、错误诊断、codegen、格式化、值渲染 |
| LSP | JSON-RPC 协议、帧解析、UTF-8 字节长度、生命周期、诊断发布、文档同步、hover、补全、定义跳转 |
| REPL | 会话持久化、失败隔离、命令解析、类型查询、结果渲染、BOM 兼容 |
| CLI | 命令解析、JSON/文本输出、退出码、`build` / `repl` 参数 |
| 属性测试 | 确定性随机表达式一致性 |

详细映射见 [测试矩阵](test-matrix.md)。

---

## 9. 工程治理

- `CHANGELOG.md`：版本变更记录；
- `CONTRIBUTING.md`：贡献与验收流程；
- `.github/workflows/ci.yml`：三平台 check / build / test、生成代码与 LSP 客户端验证、覆盖率、基准和变异测试；
- `.github/workflows/release.yml`：tag 触发的发布验证与自动 Release；
- `scripts/verify-codegen.sh`：可重复的代码生成编译验证；
- `docs/error-codes.md`：稳定诊断码目录；
- `docs/language-spec-v1.md`：语言规范；
- `docs/test-matrix.md`：测试覆盖矩阵；
- `docs/benchmarks.md`：基准方法与基线。

---

## 10. 已知边界

1. 支持用户自定义泛型函数 `fn name[T](...)`，调用点按实参类型特化返回类型；
2. `Unknown` 仅保留给未注解参数、前向引用和空数组元素，显式注解使用严格兼容；
3. 模块系统支持 `module` / `import` / `pub` 与依赖排序，并强制跨模块可见性（缺少 `import` 或非 `pub` 会产生 `E039`）；没有包管理，合并后各模块共享单一名字空间；
4. REPL 已实现（持久变量/函数、`:help`/`:env`/`:type` 等命令）；LSP 已实现流式诊断/hover/动态补全/真实定义跳转，但为全量文档同步且符号解析限当前文档；编辑器须用编译产物而非 `moon run`；没有增量编译；
5. 代码生成目标是 MoonBit 源码，不生成机器码或 wasm；
6. 性能观测同时包含原生微基准与 CLI 级粗粒度基线；基准输出在 CI 中归档，仅作趋势参考。

这些边界是项目定位的一部分，不影响当前 DSL 前端闭环。

---

## 11. 总结

当前架构可概括为：

```text
单一 AST + 多后端 + 可配置 pass 管线 + 结构化诊断 + 可验证代码生成 + CLI
```

项目已经形成从源码到值、诊断、格式化文本和 MoonBit 源码的完整闭环，具备较强的工程展示价值。它仍然是一个小型 DSL 工具链原型，而不是通用商业编译器产品。
