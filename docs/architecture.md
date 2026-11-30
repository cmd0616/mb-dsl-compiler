# mb-dsl-compiler 架构设计

## 管线总览

```
源码字符串
   │
   ▼
tokenize()  ──→  Array[Token]
   │
   ▼
parse()     ──→  Array[Stmt]  (AST)
   │
   ├──→ check()   ──→  CheckReport  (静态检查)
   │
   ├──→ eval()    ──→  Int          (解释执行)
   │
   └──→ generate() ──→  String      (代码生成)
```

## 模块职责

### 1. token.mbt
定义 `TokenKind` 枚举（Number / Ident / 运算符 / 关键字 / Eof）和 `Token` 结构。
提供工厂函数解决 MoonBit 枚举在包外不可构造的限制。

### 2. tokenizer.mbt
逐字符扫描源码，识别数字、标识符、关键字、运算符，末尾附加 `Eof` 哨兵。
空白字符（空格/制表符/换行）被跳过。

### 3. ast.mbt
`Expr` 枚举：Num / BoolLit / Var / Binary / Compare / If。
`Stmt` 枚举：Let / ExprStmt。

### 4. parser.mbt
递归下降解析器，按优先级从低到高：
- `parse_expr` → 比较运算
- `parse_add` → 加减
- `parse_term` → 乘除
- `parse_primary` → 字面量 / 变量 / 括号 / if 表达式

### 5. checker.mbt
遍历 AST，维护 `Map[String, Bool]` 记录已定义变量。
遇到未定义变量引用时记录错误。

### 6. eval.mbt
在 `Map[String, Int]` 环境上求值。
`Binary` 支持 + - * /（除零返回 0）；`Compare` 支持 > <。

### 7. codegen.mbt
把 AST 转换为 MoonBit 源码字符串，输出 `fn main()` 骨架。

## 设计决策

**为什么用工厂函数？** MoonBit 的公开枚举变体在包外不可直接构造，
通过 `TokenKind::number()`、`Expr::num()` 等公开工厂函数暴露构造能力。

**为什么用 `let _ =`？** MoonBit 不允许隐式丢弃非空返回值，
调用 `advance()` / `eat()` 时若不需要返回值必须显式忽略。

**为什么解释器与代码生成器分离？** 展示编译器多后端架构，
同一 AST 可以驱动不同输出，这是真实编译器的常见设计。

## 未来扩展

- 增加函数定义与调用
- 增加数组与字符串类型
- 增加循环语句
- 增加错误恢复机制
