# MiniLang 语言规范 v1

本规范定义 `mb-dsl-compiler` 当前对外承诺的语言边界。v1 是一个可嵌入的表达式 DSL，不追求通用编程语言能力，但要求语法、诊断和求值语义稳定可预测。

## 1. 设计目标

- 小型：核心语法可在一页内描述，适合配置表达式、规则条件和教学示例。
- 可嵌入：输入是字符串，输出是值、诊断和 MoonBit 源码。
- 可预测：相同输入在同一配置下产生相同诊断与输出。
- 可演进：错误码和阶段边界稳定，后续扩展不破坏现有规则。

## 2. 词法

支持以下 token：

| 类型 | 示例 |
|---|---|
| 数字字面量 | `0`、`1`、`42` |
| 布尔字面量 | `true`、`false` |
| 字符串字面量 | `"hello"`、`"a\nb"` |
| 标识符 | `x`、`foo`、`score` |
| 关键字 | `let`、`if`、`then`、`else`、`fn`、`module`、`import`、`pub`、`struct` |
| 运算符 | `+`、`-`、`*`、`/`、`>`、`<`、`=` |
| 分隔符 | `(`、`)`、`[`、`]`、`{`、`}`、`,`、`:`、`;`、`.` |

空白字符包括空格、制表符、换行与回车。字符串字面量支持转义：`\n`、`\t`、`\"`、`\\`。当前不支持注释。

未知字符会产生 `E002 UNKNOWN_CHARACTER` 诊断。

## 3. 语法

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
表达式 := 比较
比较   := 加法 ( ( ">" | "<" ) 加法 )*
加法   := 乘法 ( ( "+" | "-" ) 乘法 )*
乘法   := 后缀 ( ( "*" | "/" ) 后缀 )*
后缀   := 原子 ( "." ident )*
原子   := number | bool | string | array | ident
       | ident "(" args ")"
       | ident "{" ( ident ":" 表达式 ( "," ident ":" 表达式 )* )? "}"
       | "(" 表达式 ")"
       | "if" 表达式 "then" 表达式 "else" 表达式
array  := "[" [ 表达式 ( "," 表达式 )* ] "]"
args   := 表达式 ( "," 表达式 )*
```

绑定规则：

- `let` 引入变量绑定，可选类型注解会以严格兼容规则校验初始值类型。
- `fn` 定义单表达式函数体；参数可带类型注解，`-> T` 声明返回类型。
- 函数名后可跟类型参数列表 `[T, U]` 定义泛型函数；类型变量可在参数与返回注解中使用（如 `fn identity[T](x : T) -> T = x`）。类型变量在静态检查中与任意类型兼容，调用点按实参类型特化返回类型；类型参数语法错误报 `E038`。
- `module name` 声明文件所属模块名；`import name` 声明对其他模块的依赖；两者都位于语句之前，以 `;` 分隔。
- `pub` 只能修饰 `let`、`fn` 与 `struct` 声明，用于标记导出名；修饰表达式会产生 `E025`。
- `struct Name { field: T, ... }` 声明结构体类型；`Name { field: expr }` 构造值；`value.field` 访问字段。类型名必须是已声明的 struct，否则报 `E035`；未知字段报 `E036`；对非结构体值访问字段报 `E037`。
- 命名类型注解（如 `let p : Point = ...`）按严格兼容规则校验结构体类型名。
- 多文件构建时，模块名必须唯一（`E030`）、导入的模块必须存在（`E031`）、依赖不能成环（`E032`），且入口模块必须存在（`E033`）。
- 跨模块引用要求定义方模块被 `import` 且声明为 `pub`，否则报 `E039`；合并后的求值仍共享单一名字空间。
- 数组字面量要求元素类型兼容；空数组的类型视为元素类型未知的 `Array[T]`。
- 函数签名在语义检查前统一注册，允许在定义之前调用。
- 函数调用使用 `name(args)`；内置函数优先于自定义函数。
- 比较运算符优先级低于加减法，乘除法优先级高于加减法。
- 括号可以改变优先级。
- `if` 是表达式，必须有 `then` 与 `else` 分支。

## 4. 值与求值

v1 的值域与类型规则如下：

| 表达式 | 类型与结果 |
|---|---|
| 数字 | `Int` |
| `true` / `false` | `Bool` |
| 字符串 | `String` |
| 数组 `[a, b]` | `Array[T]`，元素类型必须兼容；空数组为 `Array[Unknown]` |
| 已绑定变量 | 绑定值的类型，注解优先 |
| `+ - * /` | 仅接受 `Int x Int`，结果为 `Int` |
| `> <` | 仅接受 `Int x Int`，结果为 `Bool` |
| `if c then a else b` | `c` 必须是 `Bool`，两个分支类型必须一致 |
| `abs(x)` / `max(x, y)` / `min(x, y)` / `sum(x, y)` | `Int` 参数，结果 `Int` |
| `len(x)` | `String` 或 `Array[T]` 参数，结果 `Int` |
| `sum_array(x)` | `Array[Int]` 参数，结果 `Int` |
| `first(x)` / `last(x)` | `Array[T]` 参数，结果为 `T` |

未定义变量会产生 `E001`，不再静默按 0 处理。
除零会产生 `E103`，不再静默返回 0。
非 Int 操作数参与算术或比较会产生 `E101` / `E102`。
非 Bool 条件会产生 `E104`，分支类型不一致会产生 `E105`。
未知运算符会产生 `E106`。
未知函数会产生 `E017`，调用参数数量不匹配会产生 `E018`。
函数递归深度超过 32 层会产生 `E019`，避免运行期无限递归。

源码层可直接使用 `abs`、`max`、`min`、`sum`、`sum_array`、`len`、`first`、`last`；`Array` 等价于元素类型未知的 `Array[T]`，`Array[Int]`、`Array[String]` 及嵌套数组均可声明。

## 5. 静态检查

当前检查项：

| 规则 | 诊断码 | 级别 |
|---|---|---|
| 空源码 | `E000` | Error |
| 未知字符 | `E002` | Error |
| 括号不匹配 | `E003` | Error |
| 未定义变量 | `E001` | Error |
| 零字面量 | `W001` | Warning |
| 除法操作 | `I001` | Info |
| 期望表达式 | `E010` | Error |
| 语句间缺少分号 | `E011` | Error |
| 非预期 token | `E012` | Error |
| `let` 后缺少标识符 | `E013` | Error |
| 变量后缺少赋值号 | `E014` | Error |
| `if` 缺少 `then` | `E015` | Error |
| `if` 缺少 `else` | `E016` | Error |
| 未知函数 | `E017` | Error |
| 调用参数数量不匹配 | `E018` | Error |
| 调用深度超限 | `E019` | Error |
| 未知类型注解 | `E020` | Error |
| 注解与值类型不匹配 | `E021` | Error |
| 数组元素类型不一致 | `E022` | Error |
| 数组括号不匹配 | `E023` | Error |
| 函数返回注解不匹配 | `E024` | Error |
| struct 语法错误 | `E034` | Error |
| 未知结构体类型 | `E035` | Error |
| 未知字段 | `E036` | Error |
| 非法字段访问 | `E037` | Error |
| 泛型类型参数语法错误 | `E038` | Error |
| 运算/调用参数类型不匹配 | `E101` / `E102` | Error |
| 除零 | `E103` | Error |
| 条件不是 Bool | `E104` | Error |
| 分支类型不一致 | `E105` | Error |
| 未知运算符 | `E106` | Error |

`warning` 与 `info` 不阻断求值；`error` 阻断优化并影响 `CompileResult::success()`。

解析器采用同步恢复：遇到语句间缺失分号时，会记录 `E011`，尽量停在下一个可开始语句的 token（`let`、`fn`、`if`、数字、字符串、标识符、`(`）继续解析；未知字符记为 `E002` 后跳过；括号问题记为 `E003`。所有诊断位置来自 Token 的源码字符偏移，经行列渲染后可定位到具体行和列。

## 6. 编译配置

`CompileConfig` 控制检查与优化：

| 构造函数 | check | optimize | 用途 |
|---|---:|---:|---|
| `default()` | 是 | 是 | 常规编译 |
| `fast()` | 否 | 否 | 快速求值 |
| `check_only()` | 是 | 否 | 只检查 |
| `optimize_only()` | 否 | 是 | 只优化 |
| `with_passes(passes)` | 是 | 是 | 自定义优化 pass 序列 |

优化器由可组合的 pass 序列驱动，默认顺序为：

| Pass | 名称 | 作用 |
|---|---|---|
| 常量折叠 | `constant-folding` | 对算术、比较和条件表达式做保类型折叠，并递归折叠调用实参 |
| 死绑定消除 | `dead-let-elimination` | 删除后续不再使用的 `let`，保留作为程序最终值的绑定 |

`OptimizeStats` 分别统计 `folded`、`simplified`、`eliminated`，`changed()` 汇总是否发生过优化。

代码生成器只输出实际使用到的内置函数辅助定义，并根据轻量类型推断在字符串版与数组版 `len` 之间选择；生成结果已通过 MoonBit 编译器验证。

## 7. CLI 契约

支持的命令：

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

退出码：

| 退出码 | 含义 |
|---:|---|
| 0 | 成功 |
| 1 | 编译或诊断错误 |
| 2 | 命令行参数错误 |

## 8. 非目标

v1 不承诺以下能力：

- 类型类与高阶类型注解
- 类型推导的完整 Hindley-Milner 实现
- 模块内私有作用域与跨文件符号索引（可见性检查基于模块导出表）
- 真实 wasm/wasm-gc 后端产物
- 稳定 ABI 或外部插件协议
