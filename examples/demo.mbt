// mb-dsl-compiler 使用示例
// 注意：本文件仅作演示，不被 moon check 编译（examples 目录不属于当前包）

fn demo_compile() -> Unit {
  let result = @mb-dsl-compiler.compile("let x = 2 + 3", @mb-dsl-compiler.CompileConfig::default())
  println("compile value: " + result.value.to_text())
  let success_text = if result.success() { "true" } else { "false" }
  let optimized_text = if result.optimized { "true" } else { "false" }
  println("compile success: " + success_text)
  println("compile optimized: " + optimized_text)
  println("compile diagnostics:")
  println(result.diagnostics.format_all())
  println("compile code:")
  println(result.code)
}

fn demo_eval() -> Unit {
  let r1 = @mb-dsl-compiler.eval_source("1 + 2 * 3")
  println("1 + 2 * 3 = " + r1.to_string())

  let r2 = @mb-dsl-compiler.eval_source("let x = 5; x + 1")
  println("let x = 5; x + 1 = " + r2.to_string())

  let r3 = @mb-dsl-compiler.eval_source("if 1 > 0 then 10 else 20")
  println("if 1 > 0 then 10 else 20 = " + r3.to_string())
}

fn demo_codegen() -> Unit {
  let code = @mb-dsl-compiler.generate_source("let x = 1 + 2")
  println("Generated code:")
  println(code)
}

fn demo_check() -> Unit {
  let stmts = @mb-dsl-compiler.parse("y + 1")
  let report = @mb-dsl-compiler.check(stmts)
  println("Check errors: " + report.len().to_string())
}
