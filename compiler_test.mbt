// mb-dsl-compiler 单元测试

test "词法分析：数字与标识符" {
  let tokens = @mb-dsl-compiler.tokenize("123 abc")
  assert_eq(tokens.length(), 3)
  assert_eq(tokens[0].kind == @mb-dsl-compiler.TokenKind::number(), true)
  assert_eq(tokens[1].kind == @mb-dsl-compiler.TokenKind::ident(), true)
  assert_eq(tokens[2].kind == @mb-dsl-compiler.TokenKind::eof(), true)
}

test "词法分析：运算符与关键字" {
  let tokens = @mb-dsl-compiler.tokenize("let x = 1 + 2")
  assert_eq(tokens.length(), 7)
}

test "场景一：算术表达式求值" {
  assert_eq(@mb-dsl-compiler.eval_source("1 + 2 * 3"), 7)
  assert_eq(@mb-dsl-compiler.eval_source("(1 + 2) * 3"), 9)
  assert_eq(@mb-dsl-compiler.eval_source("10 - 4 / 2"), 8)
}

test "场景二：变量绑定与语句" {
  assert_eq(@mb-dsl-compiler.eval_source("let x = 5; x + 1"), 6)
  assert_eq(@mb-dsl-compiler.eval_source("let a = 2; let b = 3; a * b"), 6)
}

test "场景三：条件表达式" {
  assert_eq(@mb-dsl-compiler.eval_source("if 1 > 0 then 10 else 20"), 10)
  assert_eq(@mb-dsl-compiler.eval_source("if 1 < 0 then 10 else 20"), 20)
}

test "静态检查：未定义变量" {
  let stmts = @mb-dsl-compiler.parse("x + 1")
  let report = @mb-dsl-compiler.check(stmts)
  assert_eq(report.len() > 0, true)
}

test "代码生成：输出 MoonBit 源码" {
  let code = @mb-dsl-compiler.generate_source("let x = 1 + 2")
  assert_eq(code.contains("fn main()"), true)
  assert_eq(code.contains("let x"), true)
  assert_eq(code.contains("+"), true)
}

test "完整管线：解析到求值" {
  let source = "let n = 2 + 3 * 4; if n > 10 then n else 0"
  assert_eq(@mb-dsl-compiler.eval_source(source), 14)
}

test "值类型系统：构造与类型查询" {
  let i = @mb-dsl-compiler.Value::int(42)
  let b = @mb-dsl-compiler.Value::bool(true)
  let s = @mb-dsl-compiler.Value::string("hello")
  assert_eq(i.kind() == @mb-dsl-compiler.ValueKind::int_type(), true)
  assert_eq(b.kind() == @mb-dsl-compiler.ValueKind::bool_type(), true)
  assert_eq(s.kind() == @mb-dsl-compiler.ValueKind::string_type(), true)
  assert_eq(i.to_text(), "42")
  assert_eq(s.to_text(), "hello")
}

test "值类型系统：数组与相等比较" {
  let arr = @mb-dsl-compiler.Value::array([@mb-dsl-compiler.Value::int(1), @mb-dsl-compiler.Value::int(2)])
  assert_eq(arr.kind() == @mb-dsl-compiler.ValueKind::array_type(), true)
  assert_eq(arr.to_text(), "[1, 2]")
  assert_eq(@mb-dsl-compiler.Value::equal(arr, @mb-dsl-compiler.Value::array([@mb-dsl-compiler.Value::int(1), @mb-dsl-compiler.Value::int(2)])), true)
  assert_eq(@mb-dsl-compiler.Value::equal(arr, @mb-dsl-compiler.Value::array([@mb-dsl-compiler.Value::int(2)])), false)
}

test "内置函数：数学与数组操作" {
  assert_eq(@mb-dsl-compiler.abs_int(-7), 7)
  assert_eq(@mb-dsl-compiler.max_int(3, 9), 9)
  assert_eq(@mb-dsl-compiler.min_int(3, 9), 3)
  assert_eq(@mb-dsl-compiler.sum_array([1, 2, 3]), 6)
  assert_eq(@mb-dsl-compiler.max_array([4, 1, 7]), 7)
  assert_eq(@mb-dsl-compiler.reverse_array([1, 2, 3])[0], 3)
  assert_eq(@mb-dsl-compiler.is_even(4), true)
  assert_eq(@mb-dsl-compiler.pow_int(2, 5), 32)
}

test "内置函数表：注册与查询" {
  let table = @mb-dsl-compiler.BuiltinTable::new()
  assert_eq(table.has("abs"), true)
  assert_eq(table.has("unknown"), false)
  assert_eq(table.count(), 7)
  assert_eq(table.at(0), "abs")
}

test "诊断系统：级别与收集" {
  let bag = @mb-dsl-compiler.DiagnosticBag::new()
  bag.error("E001", "test error", 5)
  bag.warning("W001", "test warning", 10)
  assert_eq(bag.len(), 2)
  assert_eq(bag.error_count(), 1)
  assert_eq(bag.has_errors(), true)
  assert_eq(bag.at(0).is_error(), true)
  assert_eq(bag.at(1).format().contains("warning"), true)
}

test "常量折叠：算术与比较" {
  let expr = @mb-dsl-compiler.Expr::binary("*", @mb-dsl-compiler.Expr::num(2), @mb-dsl-compiler.Expr::num(3))
  let folded = @mb-dsl-compiler.fold_int(expr)
  match folded {
    Some(n) => assert_eq(n, 6)
    None => assert_eq(1, 0)
  }
  let (stmts, stats) = @mb-dsl-compiler.optimize_source("let x = 2 + 3; x * 4")
  assert_eq(stats.folded > 0, true)
  assert_eq(@mb-dsl-compiler.eval(stmts), 20)
}

test "类型化求值器：@mb-dsl-compiler.Value 结果" {
  assert_eq(@mb-dsl-compiler.eval_value_source("1 + 2").as_int(), 3)
  assert_eq(@mb-dsl-compiler.eval_value_source("if 1 > 0 then 10 else 20").as_int(), 10)
  let (_, bindings) = @mb-dsl-compiler.eval_with_trace(@mb-dsl-compiler.parse("let x = 1 + 2; x * 3"))
  assert_eq(bindings.length(), 2)
  assert_eq(bindings[0].contains("x=3"), true)
}

test "函数表：定义与查询" {
  let table = @mb-dsl-compiler.FunctionTable::new()
  table.register(@mb-dsl-compiler.FunctionDef::new("double", ["x"], @mb-dsl-compiler.Expr::variable("x")))
  assert_eq(table.has("double"), true)
  assert_eq(table.count(), 1)
  assert_eq(table.validate_call("double", 1), true)
  assert_eq(table.validate_call("double", 2), false)
  assert_eq(@mb-dsl-compiler.all_defined(@mb-dsl-compiler.parse("1 + 2"), table), true)
}

test "格式化器：规范化输出" {
  let opts = @mb-dsl-compiler.FormatOptions::default()
  let text = @mb-dsl-compiler.format_source("let x = 1 + 2", opts)
  assert_eq(text.contains("let x"), true)
  assert_eq(text.contains("+"), true)
  let compact = @mb-dsl-compiler.format_source("1 + 2", @mb-dsl-compiler.FormatOptions::compact())
  assert_eq(compact.contains(" "), false)
}

test "AST 遍历：统计与变量收集" {
  let expr = @mb-dsl-compiler.Expr::binary("+", @mb-dsl-compiler.Expr::variable("x"), @mb-dsl-compiler.Expr::num(1))
  let stats = @mb-dsl-compiler.stats_of(expr)
  assert_eq(stats.variables, 1)
  assert_eq(stats.literals, 1)
  assert_eq(stats.operations, 1)
  assert_eq(stats.total(), 3)
  assert_eq(@mb-dsl-compiler.variables_in(expr).length(), 1)
  assert_eq(@mb-dsl-compiler.has_variable(expr, "x"), true)
  assert_eq(@mb-dsl-compiler.is_constant(expr), false)
  assert_eq(@mb-dsl-compiler.depth_of(expr), 2)
  let replaced = @mb-dsl-compiler.substitute(expr, "x", @mb-dsl-compiler.Expr::num(5))
  assert_eq(@mb-dsl-compiler.fold_int(replaced) == Some(6), true)
  assert_eq(@mb-dsl-compiler.CompileStage::lex().name(), "lex")
}

test "统一编译入口：配置与结果" {
  let result = @mb-dsl-compiler.compile("let x = 2 + 3", @mb-dsl-compiler.CompileConfig::default())
  assert_eq(result.success(), true)
  assert_eq(result.value.as_int(), 5)
  assert_eq(result.code.contains("fn main"), true)
  assert_eq(@mb-dsl-compiler.quick_eval("3 * 7").as_int(), 21)
  assert_eq(@mb-dsl-compiler.lint("x + 1").has_errors(), true)
  assert_eq(@mb-dsl-compiler.source_complexity("1 + 2") > 0, true)
}

test "统一编译入口：三个核心场景" {
  let config = @mb-dsl-compiler.CompileConfig::default()

  let arithmetic = @mb-dsl-compiler.compile("1 + 2 * 3", config)
  assert_eq(arithmetic.success(), true)
  assert_eq(arithmetic.value.as_int(), 7)
  assert_eq(arithmetic.code.contains("fn main"), true)

  let binding = @mb-dsl-compiler.compile("let x = 5; x + 1", config)
  assert_eq(binding.success(), true)
  assert_eq(binding.value.as_int(), 6)

  let branch = @mb-dsl-compiler.compile("if 1 > 0 then 10 else 20", config)
  assert_eq(branch.success(), true)
  assert_eq(branch.value.as_int(), 10)
}

test "统一编译入口：配置、诊断与优化" {
  let optimized = @mb-dsl-compiler.compile("let x = 2 + 3; x * 4", @mb-dsl-compiler.CompileConfig::default())
  assert_eq(optimized.success(), true)
  assert_eq(optimized.value.as_int(), 20)
  assert_eq(optimized.optimized, true)

  let fast = @mb-dsl-compiler.compile("y + 1", @mb-dsl-compiler.CompileConfig::fast())
  assert_eq(fast.success(), false)
  assert_eq(fast.diagnostics.format_all().contains("E001"), true)
  assert_eq(fast.optimized, false)

  let checked = @mb-dsl-compiler.compile("y + 1", @mb-dsl-compiler.CompileConfig::check_only())
  assert_eq(checked.success(), false)
  assert_eq(checked.diagnostics.has_errors(), true)
  assert_eq(checked.optimized, false)
}

test "parse_tokens：复用 token 序列" {
  let tokens = @mb-dsl-compiler.tokenize("let x = 1 + 2; x")
  let stmts = @mb-dsl-compiler.parse_tokens(tokens)
  assert_eq(stmts.length(), 2)
  assert_eq(@mb-dsl-compiler.parse_tokens([]).length(), 0)
}

test "诊断桥接：检查报告保留级别" {
  let warning_bag = @mb-dsl-compiler.from_report(@mb-dsl-compiler.check(@mb-dsl-compiler.parse("if 1 > 0 then 10 else 20")))
  assert_eq(warning_bag.has_errors(), false)
  assert_eq(warning_bag.len() > 0, true)
  assert_eq(warning_bag.at(0).format().contains("warning"), true)

  let info_bag = @mb-dsl-compiler.from_report(@mb-dsl-compiler.check(@mb-dsl-compiler.parse("10 / 2")))
  assert_eq(info_bag.has_errors(), false)
  assert_eq(info_bag.format_all().contains("info"), true)

  let error_bag = @mb-dsl-compiler.from_report(@mb-dsl-compiler.check(@mb-dsl-compiler.parse("x + 1")))
  assert_eq(error_bag.has_errors(), true)
}

test "边界输入：空源码与未知字符" {
  let empty = @mb-dsl-compiler.compile("   ", @mb-dsl-compiler.CompileConfig::default())
  assert_eq(empty.success(), false)
  assert_eq(empty.diagnostics.format_all().contains("empty source"), true)
  assert_eq(empty.value.as_int(), 0)
  assert_eq(empty.code, "")

  let unknown = @mb-dsl-compiler.compile("1 @ 2", @mb-dsl-compiler.CompileConfig::fast())
  assert_eq(unknown.success(), false)
  assert_eq(unknown.diagnostics.format_all().contains("unknown character"), true)
}

test "边界输入：括号不匹配" {
  let unclosed = @mb-dsl-compiler.compile("(1 + 2", @mb-dsl-compiler.CompileConfig::fast())
  assert_eq(unclosed.success(), false)
  assert_eq(unclosed.diagnostics.format_all().contains("unclosed parenthesis"), true)

  let unmatched = @mb-dsl-compiler.compile("1 + 2)", @mb-dsl-compiler.CompileConfig::fast())
  assert_eq(unmatched.success(), false)
  assert_eq(unmatched.diagnostics.format_all().contains("unmatched parenthesis"), true)
}
