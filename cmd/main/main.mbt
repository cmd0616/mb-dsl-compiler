// mb-dsl-compiler 命令行入口
// 运行：moon run cmd/main

fn main {
  println("=== mb-dsl-compiler demo ===")
  println("-- eval --")
  println("1 + 2 * 3 = " + @compiler.eval_source("1 + 2 * 3").to_string())
  println("let x = 5; x + 1 = " + @compiler.eval_source("let x = 5; x + 1").to_string())
  println("-- compile --")
  let result = @compiler.compile("let x = 2 + 3", @compiler.CompileConfig::default())
  println("success: " + result.success().to_string())
  println("value: " + result.value.to_text())
}
