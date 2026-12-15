# 测试矩阵

当前测试总数：**123**，全部通过。

| 层次 | 主要文件 | 覆盖内容 |
|---|---|---|
| 词法 | `compiler_test.mbt`、`parser_recovery_test.mbt` | 数字、标识符、关键字、字符串转义、数组括号、冒号、Token 位置 |
| 解析 | `parser_recovery_test.mbt`、`compiler_test.mbt` | 运算符优先级、if、函数、类型注解、数组、缺失分号、未知字符、括号恢复、`module` / `import` / `pub` 语法与诊断 |
| 诊断码与渲染 | `diagnostic_cli_test.mbt` | `DiagnosticCode`、目录渲染、行列定位、源码上下文、紧凑诊断 |
| 语义 | `semantic_test.mbt`、`compiler_test.mbt` | 类型规则、除零、Bool 条件、分支一致性、`Array[T]` 元素类型、严格注解兼容、返回注解校验 |
| 求值 | `compiler_test.mbt`、`semantic_test.mbt` | Int/Bool/String/Array、内置函数、自定义函数、前向调用、递归深度保护 |
| 优化 | `compiler_test.mbt` | 常量折叠、保类型折叠、死绑定消除、自定义 pass 配置 |
| 格式化 | `compiler_test.mbt` | 默认/紧凑模式、字符串转义、数组、函数、类型注解 |
| 代码生成 | `compiler_test.mbt` | 按需 helper、类型注解、数组生成、内置函数映射 |
| 模块系统 | `compiler_test.mbt` | `Program` 解析、模块图、重名/未知导入/环诊断、拓扑排序、带路径文件推导模块名、多文件合并编译、入口缺失、跨模块可见性 `E039`、错误码目录穷举 |
| 类型系统 | `compiler_test.mbt` | struct 声明/构造/字段访问、泛型函数与类型变量兼容、调用点返回类型特化、用户函数优先于内置函数、类型注解、错误诊断、codegen、格式化、值渲染、REPL 持久化 |
| LSP | `lsp_test.mbt`、`scripts/verify-lsp.sh` | JSON-RPC 协议、帧解析、UTF-8 字节长度、生命周期、诊断发布、文档同步、hover、动态字段补全、精确定义跳转、semantic tokens、签名帮助、代码动作、流式逐帧响应 |
| REPL | `compiler_test.mbt` | 会话持久化、失败隔离、命令解析、类型查询、结果渲染、BOM 兼容、`repl` CLI 参数 |
| CLI | `diagnostic_cli_test.mbt`、`compiler_test.mbt` | 参数解析、命令映射、JSON/文本渲染、退出状态、`build` 参数解析 |
| 属性测试 | `property_test.mbt` | 确定性随机算术、数组长度/求和、let 绑定一致性 |
| 生成代码编译 | `scripts/verify-codegen.sh` | 覆盖 `Array[String]`、返回注解与泛型辅助函数的生成源码，并通过 `moon check` |

## 验证命令

```bash
moon check
moon test
bash scripts/verify-codegen.sh
bash scripts/verify-lsp.sh
bash scripts/coverage.sh
moon bench --no-parallelize
python scripts/mutation_test.py
```

CI 在 Ubuntu、Windows 与 macOS 三平台运行 check/build/test 与端到端脚本；覆盖率与基准在 Ubuntu 生成报告，变异测试设 80% 得分阈值（当前 90%）。

## 覆盖边界

以下能力目前没有自动化测试：

- 真实后端产物（当前只生成 MoonBit 源码）。
- LSP 增量文档同步与跨文件符号解析（当前为全量同步，符号解析限当前文档）。
- 并发或增量编译（当前不在项目范围内）。
- 变异测试中 `lsp_symbols.mbt` 的一个等价变异体（尾随 EOF 的 token 流使循环边界在语义上等价）。
