# 诊断码目录

诊断码是 `mb-dsl-compiler` 对外稳定契约的一部分。调用方应优先按码判断，而不是按消息文本判断。

## 错误码

| Code | 名称 | 级别 | 含义 | 处理建议 |
|---|---|---|---|---|
| `E000` | `EMPTY_SOURCE` | Error | 源码没有有效 token | 检查输入是否为空 |
| `E001` | `UNDEFINED_VARIABLE` | Error | 使用未定义变量 | 在使用前添加 `let` 绑定 |
| `E002` | `UNKNOWN_CHARACTER` | Error | 出现语言不支持的字符 | 检查非法字符或添加语法支持 |
| `E003` | `UNMATCHED_PARENTHESIS` | Error | 括号不匹配或未闭合 | 检查 `(` 与 `)` 是否成对 |
| `E010` | `EXPECTED_EXPRESSION` | Error | 期望表达式 | 检查运算符右侧或语句主体 |
| `E011` | `EXPECTED_SEMICOLON` | Error | 语句间缺少分号 | 在语句之间添加 `;` |
| `E012` | `UNEXPECTED_TOKEN` | Error | 非预期 token | 检查当前位置语法 |
| `E013` | `EXPECTED_IDENTIFIER` | Error | `let` 后缺少标识符 | 写成 `let name = ...` |
| `E014` | `EXPECTED_ASSIGN` | Error | 变量名后缺少赋值号 | 补上 `=` |
| `E015` | `EXPECTED_THEN` | Error | `if` 缺少 `then` | 补上 `then` 分支 |
| `E016` | `EXPECTED_ELSE` | Error | `if` 缺少 `else` | 补上 `else` 分支 |
| `E017` | `UNKNOWN_FUNCTION` | Error | 调用了未定义函数 | 先定义函数或改用内置函数 |
| `E018` | `CALL_ARITY_MISMATCH` | Error | 调用参数数量不匹配，或函数语法缺少 `(` / `)` | 检查形参与实参数量及括号 |
| `E019` | `CALL_DEPTH_EXCEEDED` | Error | 函数递归深度超过 32 层 | 消除递归或改写为迭代表达式 |
| `E020` | `UNKNOWN_TYPE` | Error | 类型注解无法识别 | 使用 `Int` / `Bool` / `String` / `Array` |
| `E021` | `ANNOTATION_MISMATCH` | Error | 值与类型注解不匹配 | 调整注解或初始值类型 |
| `E022` | `ARRAY_ELEMENT_TYPE` | Error | 数组元素类型不一致 | 让所有元素类型兼容 |
| `E023` | `UNMATCHED_BRACKET` | Error | 数组括号不匹配 | 检查 `[` 与 `]` 是否成对 |
| `E024` | `RETURN_TYPE_MISMATCH` | Error | 函数体类型与返回注解不匹配 | 调整返回注解或函数体类型 |
| `E025` | `INVALID_PUB` | Error | `pub` 未出现在函数或 let 声明前 | 将 `pub` 移到声明之前 |
| `E026` | `EXPECTED_MODULE_NAME` | Error | `module` 后缺少模块名 | 补充合法标识符作为模块名 |
| `E027` | `EXPECTED_IMPORT_NAME` | Error | `import` 后缺少模块名 | 补充要导入的模块名 |
| `E030` | `DUPLICATE_MODULE` | Error | 多个文件声明了相同模块名 | 保证模块名唯一 |
| `E031` | `UNKNOWN_IMPORT` | Error | 导入的模块不存在 | 检查模块名或添加对应源文件 |
| `E032` | `CIRCULAR_IMPORT` | Error | 模块依赖形成环 | 打断循环依赖 |
| `E033` | `ENTRY_NOT_FOUND` | Error | 指定的入口模块不存在 | 检查入口名或模块声明 |
| `E034` | `STRUCT_SYNTAX` | Error | struct 声明或字面量语法错误 | 检查 struct 声明与构造格式 |
| `E035` | `UNKNOWN_STRUCT` | Error | 使用了未声明的结构体类型 | 先声明 struct 或修正类型名 |
| `E036` | `UNKNOWN_FIELD` | Error | 字段在结构体类型中不存在 | 检查字段名与 struct 声明 |
| `E037` | `INVALID_FIELD_ACCESS` | Error | 字段访问的对象不是结构体值 | 对结构体值使用 `.` 访问字段 |
| `E038` | `GENERIC_SYNTAX` | Error | 泛型类型参数语法错误 | 检查 `[T, U]` 参数列表格式 |
| `E039` | `INVISIBLE_NAME` | Error | 跨模块引用了未导入或未 pub 的名字 | `import` 定义模块并将声明标记为 `pub` |
| `E101` | `TYPE_MISMATCH_LHS` | Error | 左操作数类型不匹配 | 使用 `Int` 左操作数 |
| `E102` | `TYPE_MISMATCH_RHS` | Error | 右操作数类型不匹配 | 使用 `Int` 右操作数 |
| `E103` | `DIVISION_BY_ZERO` | Error | 除数为零 | 确保除数不为零 |
| `E104` | `INVALID_CONDITION` | Error | `if` 条件不是 `Bool` | 使用比较表达式作为条件 |
| `E105` | `BRANCH_TYPE_MISMATCH` | Error | `if` 分支类型不一致 | 让两个分支返回相同类型 |
| `E106` | `UNKNOWN_OPERATOR` | Error | 未知运算符 | 使用 `+ - * / > <` |
| `E999` | `INTERNAL` | Error | 未分类诊断 | 通常表示实现缺陷 |

## 警告码

| Code | 名称 | 级别 | 含义 | 处理建议 |
|---|---|---|---|---|
| `W001` | `ZERO_LITERAL` | Warning | 出现零字面量 | 确认是否是有意使用 |

## 信息码

| Code | 名称 | 级别 | 含义 | 处理建议 |
|---|---|---|---|---|
| `I001` | `DIVISION_OPERATION` | Info | 使用除法运算 | 确认除数不为零 |

## CLI 码

| Code | 含义 | 退出码 |
|---|---|---:|
| `ECLI` | 命令行参数错误 | 2 |

## 渲染格式

文本格式：

```text
E001 error: undefined variable: x @ pos 8
```

源码上下文格式：

```text
E001 error: undefined variable: x
  --> 1:9
   |
 1 | let y = 1; x
   |         ^
```

JSON 风格结果包含：

```json
{
  "command": "eval",
  "success": true,
  "value": "7",
  "diagnostics": 0,
  "errors": 0,
  "optimized": true,
  "code": "fn main() -> Unit { ... }"
}
```

调用方可使用：

```moonbit
let code = @mb-dsl-compiler.DiagnosticCode::from_text("E001")
let text = code.text()
let description = code.description()
let catalog = @mb-dsl-compiler.render_diagnostic_catalog()
```
