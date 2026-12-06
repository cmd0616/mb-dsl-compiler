# mb-dsl-compiler

**A small expression DSL compiler for MoonBit** — 完整的编译器前端管线：词法分析 → 递归下降解析 → AST → 静态检查 → 解释执行 / 代码生成。

## 为什么需要它

MoonBit 生态缺少一个轻量的、可嵌入的表达式 DSL 编译器示例。本项目提供一个从零实现的编译器前端，展示如何把源码字符串经过完整管线转换为可执行结果或目标代码。

## 核心模块

| 模块 | 职责 |
|---|---|
| `token` | 词法单元定义：TokenKind 枚举 + Token 结构 |
| `tokenizer` | 词法分析：源码字符串 → Token 序列 |
| `ast` | 抽象语法树：Expr / Stmt 节点 |
| `parser` | 递归下降解析：Token 序列 → 语句数组 |
| `checker` | 静态检查：变量定义检查 + 表达式遍历 |
| `eval` | 解释器：在环境 Map 上求值 |
| `codegen` | 代码生成：AST → MoonBit 源码 |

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
moon check   # 0 errors
moon test    # 8 tests passed
```

## 技术深度

1. 递归下降解析，正确处理运算符优先级与括号
2. 静态检查器追踪变量定义，提前发现未定义变量
3. 解释器与代码生成器共享同一 AST，展示多后端架构
4. 工厂函数模式解决 MoonBit 枚举可见性问题

## License

本项目采用 Apache License, Version 2.0。完整许可证正文见 [LICENSE](LICENSE)。

版权声明见 [NOTICE](NOTICE)。第三方代码与资源说明见 [THIRD-PARTY.md](THIRD-PARTY.md)。
