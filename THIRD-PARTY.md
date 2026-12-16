# 第三方代码与资源说明

本项目仓库内的编译器前端实现（词法分析、语法解析、AST、静态检查、解释器、代码生成器、格式化器及测试）均为项目直接编写，未复制第三方源码，也未捆绑第三方资源文件。

项目仅使用 MoonBit 工具链和 MoonBit 标准库进行开发与测试；根包 `moon.pkg` 导入 `moonbitlang/core/json` 与 `moonbitlang/core/bench`，子包另使用 `moonbitlang/async`、`moonbitlang/core/encoding/utf8` 与 `@env` 等标准库包，没有第三方源码或资源文件。

本说明用于补充许可证合规信息，不改变 `LICENSE` 文件中的 Apache-2.0 授权条款。
