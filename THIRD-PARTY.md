# Third-Party Code and Resources

The compiler frontend implementation in this repository—lexer, parser, AST, static checker, interpreter, code generator, formatter, and tests—was written directly for this project. No third-party source code or bundled third-party resource files are included.

The project uses only the MoonBit toolchain and MoonBit standard library for development and testing. The root package `moon.pkg` imports `moonbitlang/core/json` and `moonbitlang/core/bench`; subpackages also use standard library packages such as `moonbitlang/async`, `moonbitlang/core/encoding/utf8`, and `@env`. There is no third-party source code or resource file bundled in the repository.

This notice supplements license compliance information and does not change the Apache-2.0 terms in [LICENSE](LICENSE).
