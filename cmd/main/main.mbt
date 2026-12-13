// mb-dsl-compiler 命令行入口
// 运行：moon run cmd/main -- "1 + 2 * 3"
// 无参数时运行内置示例。

async fn main {
  let argv = @env.args()
  let expr = if argv.length() > 1 {
    argv[1]
  } else {
    "let x = 2 + 3; x * 2"
  }

  @stdio.stdout.text.write("=== mb-dsl-compiler ===\n")
  @stdio.stdout.text.write("expression: " + expr + "\n")

  let result = @compiler.compile(expr, @compiler.CompileConfig::default())
  @stdio.stdout.text.write("success: " + result.success().to_string() + "\n")
  @stdio.stdout.text.write("value: " + result.value.to_text() + "\n")
  @stdio.stdout.text.write("diagnostics:\n" + result.diagnostics.format_all() + "\n")
  @stdio.stdout.text.write("generated code:\n" + result.code + "\n")
}
