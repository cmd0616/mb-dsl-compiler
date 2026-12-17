// mb-dsl-compiler 单元测试

test "语义类型：未知类型判定不会被反向比较破坏" {
  assert_eq(@mb-dsl-compiler.SemanticType::unknown().is_unknown(), true)
  assert_eq(@mb-dsl-compiler.SemanticType::int_type().is_unknown(), false)
}

test "语义报告：越界索引返回内部诊断" {
  let report = @mb-dsl-compiler.semantic_check(@mb-dsl-compiler.parse("let x = 1"))
  assert_eq(report.at(-1).to_text().contains("E999"), true)
  assert_eq(report.at(report.len()).to_text().contains("E999"), true)
}

test "模块图：越界索引返回空编译单元" {
  let empty : Array[@mb-dsl-compiler.Stmt] = []
  let graph = @mb-dsl-compiler.ModuleGraph::new(
    [@mb-dsl-compiler.ModuleUnit::new("", "", @mb-dsl-compiler.Program::new(empty))],
    @mb-dsl-compiler.DiagnosticBag::new(),
  )
  assert_eq(graph.unit_at(-1).name, "")
  assert_eq(graph.unit_at(graph.len()).name, "")
}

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
  assert_eq(table.count(), 8)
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

test "统一类型查询：REPL 会话中的函数与字段" {
  let session = @mb-dsl-compiler.ReplSession::new()
  let _ = session.eval("fn double(x : Int) -> Int = x * 2")
  let _ = session.eval("let n = 21")
  assert_eq(session.type_of_source("n"), "Int")
  assert_eq(session.type_of_source("double(n)"), "Int")
  assert_eq(session.type_of_source("true"), "Bool")
}

test "优化器：类型保持且未改变时不虚报 optimized" {
  let bool_add = @mb-dsl-compiler.Expr::binary(
    "+",
    @mb-dsl-compiler.Expr::bool(true),
    @mb-dsl-compiler.Expr::bool(false),
  )
  assert_eq(@mb-dsl-compiler.fold_int(bool_add) == None, true)
  match @mb-dsl-compiler.fold_typed(bool_add) {
    Some(_) => assert_eq(false, true)
    None => assert_eq(true, true)
  }

  let plain = @mb-dsl-compiler.optimize_source("let x = 42; x")
  assert_eq(plain.1.changed(), false)
  let folded = @mb-dsl-compiler.optimize_source("let x = 2 + 3; x * 4")
  assert_eq(folded.1.changed(), true)
  assert_eq(@mb-dsl-compiler.eval(folded.0), 20)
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

test "第四阶段：Bool 与字符串字面量端到端" {
  let boolean = @mb-dsl-compiler.compile("true", @mb-dsl-compiler.CompileConfig::default())
  assert_eq(boolean.success(), true)
  assert_eq(boolean.value.to_text(), "true")

  let text = @mb-dsl-compiler.compile("\"hello\"", @mb-dsl-compiler.CompileConfig::default())
  assert_eq(text.success(), true)
  assert_eq(text.value.to_text(), "hello")

  let escaped = @mb-dsl-compiler.compile("\"a\\nb\"", @mb-dsl-compiler.CompileConfig::default())
  assert_eq(escaped.value.to_text().contains("\n"), true)
}

test "第四阶段：自定义函数定义与调用" {
  let result = @mb-dsl-compiler.compile(
    "fn double(x) = x * 2; double(21)",
    @mb-dsl-compiler.CompileConfig::default(),
  )
  assert_eq(result.success(), true)
  assert_eq(result.value.as_int(), 42)
  assert_eq(result.code.contains("fn double"), true)
  assert_eq(result.code.contains("double(21)"), true)
}

test "第四阶段：函数前向调用" {
  let result = @mb-dsl-compiler.compile(
    "later(2); fn later(x) = x + 1",
    @mb-dsl-compiler.CompileConfig::default(),
  )
  assert_eq(result.success(), true)
  assert_eq(result.value.as_int(), 3)
}

test "第四阶段：内置函数端到端" {
  let config = @mb-dsl-compiler.CompileConfig::default()
  let abs = @mb-dsl-compiler.compile("abs(0 - 7)", config)
  assert_eq(abs.success(), true)
  assert_eq(abs.value.as_int(), 7)

  let maximum = @mb-dsl-compiler.compile("max(3, 9)", config)
  assert_eq(maximum.success(), true)
  assert_eq(maximum.value.as_int(), 9)

  let length = @mb-dsl-compiler.compile("len(\"hello\")", config)
  assert_eq(length.success(), true)
  assert_eq(length.value.as_int(), 5)

  let code = @mb-dsl-compiler.generate_source("max(1, 2)")
  assert_eq(code.contains("fn mb_max"), true)
  assert_eq(code.contains("mb_max(1, 2)"), true)
}

test "第四阶段：调用错误诊断" {
  let config = @mb-dsl-compiler.CompileConfig::default()
  let unknown = @mb-dsl-compiler.compile("missing(1)", config)
  assert_eq(unknown.success(), false)
  assert_eq(unknown.diagnostics.format_all().contains("E017"), true)

  let arity = @mb-dsl-compiler.compile("max(1)", config)
  assert_eq(arity.success(), false)
  assert_eq(arity.diagnostics.format_all().contains("E018"), true)

  assert_eq(@mb-dsl-compiler.DiagnosticCode::from_text("E019").description().contains("depth"), true)
  assert_eq(@mb-dsl-compiler.render_diagnostic_catalog().contains("E017"), true)
}

test "第四阶段：递归调用深度保护" {
  let table = @mb-dsl-compiler.FunctionTable::new()
  table.register(@mb-dsl-compiler.FunctionDef::new(
    "loop",
    ["x"],
    @mb-dsl-compiler.Expr::call("loop", [@mb-dsl-compiler.Expr::variable("x")]),
  ))
  let outcome = @mb-dsl-compiler.eval_value_with_functions(
    @mb-dsl-compiler.Expr::call("loop", [@mb-dsl-compiler.Expr::num(1)]),
    @mb-dsl-compiler.ValueEnv::new(),
    table,
    0,
  )
  assert_eq(outcome.success(), false)
  assert_eq(outcome.diagnostics.format_all().contains("E019"), true)
}

test "第四阶段：格式化器与遍历器覆盖新节点" {
  let compact = @mb-dsl-compiler.format_source(
    "fn add(x) = x + 1; add(2)",
    @mb-dsl-compiler.FormatOptions::compact(),
  )
  assert_eq(compact.contains("fn add(x) = x+1"), true)
  assert_eq(compact.contains("add(2)"), true)

  let text = @mb-dsl-compiler.Expr::string("hi")
  assert_eq(@mb-dsl-compiler.is_literal(text), true)
  assert_eq(@mb-dsl-compiler.node_count(text), 1)

  let call = @mb-dsl-compiler.Expr::call("abs", [@mb-dsl-compiler.Expr::num(1)])
  assert_eq(@mb-dsl-compiler.is_constant(call), false)
  assert_eq(@mb-dsl-compiler.variables_in(call).length(), 0)
}

test "第五阶段：代码生成按需输出辅助函数" {
  let code = @mb-dsl-compiler.generate_source("max(3, 9)")
  assert_eq(code.contains("fn mb_max"), true)
  assert_eq(code.contains("fn mb_abs"), false)
  assert_eq(code.contains("fn mb_len_string"), false)

  let text_code = @mb-dsl-compiler.generate_source("let s = \"hi\"; len(s)")
  assert_eq(text_code.contains("mb_len_string(s)"), true)
  assert_eq(text_code.contains("mb_len_generic(s)"), false)
  assert_eq(text_code.contains("fn mb_max"), false)
}

test "第五阶段：可组合优化 pass" {
  assert_eq(@mb-dsl-compiler.default_passes().length(), 2)
  assert_eq(@mb-dsl-compiler.OptimizePass::constant_folding().name(), "constant-folding")
  assert_eq(@mb-dsl-compiler.OptimizePass::dead_let().name(), "dead-let-elimination")

  let (stmts, stats) = @mb-dsl-compiler.optimize_with_passes(
    @mb-dsl-compiler.parse("let unused = 7; 1 + 2"),
    [@mb-dsl-compiler.OptimizePass::dead_let()],
  )
  assert_eq(stats.eliminated, 1)
  assert_eq(stats.changed(), true)
  assert_eq(stats.total(), 1)
  assert_eq(stmts.length(), 1)
  assert_eq(@mb-dsl-compiler.eval(stmts), 3)
}

test "第五阶段：自定义编译配置使用指定 pass" {
  let config = @mb-dsl-compiler.CompileConfig::with_passes([@mb-dsl-compiler.OptimizePass::dead_let()])
  let result = @mb-dsl-compiler.compile("let unused = 1; 2", config)
  assert_eq(result.success(), true)
  assert_eq(result.optimized, true)
  assert_eq(result.value.as_int(), 2)
}

test "第六阶段：数组字面量与数组内置函数" {
  let config = @mb-dsl-compiler.CompileConfig::default()
  let length = @mb-dsl-compiler.compile("len([1, 2, 3])", config)
  assert_eq(length.success(), true)
  assert_eq(length.value.as_int(), 3)

  let first = @mb-dsl-compiler.compile("first([4, 5])", config)
  assert_eq(first.success(), true)
  assert_eq(first.value.as_int(), 4)

  let last = @mb-dsl-compiler.compile("last([4, 5])", config)
  assert_eq(last.success(), true)
  assert_eq(last.value.as_int(), 5)

  let total = @mb-dsl-compiler.compile("sum_array([1, 2, 3])", config)
  assert_eq(total.success(), true)
  assert_eq(total.value.as_int(), 6)
}

test "第六阶段：类型注解端到端" {
  let config = @mb-dsl-compiler.CompileConfig::default()
  let bound = @mb-dsl-compiler.compile("let x : Int = 1 + 2; x", config)
  assert_eq(bound.success(), true)
  assert_eq(bound.value.as_int(), 3)

  let mismatch = @mb-dsl-compiler.compile("let x : Int = true; x", config)
  assert_eq(mismatch.success(), false)
  assert_eq(mismatch.diagnostics.format_all().contains("E021"), true)

  let function = @mb-dsl-compiler.compile("fn add(x : Int, y : Int) = x + y; add(2, 3)", config)
  assert_eq(function.success(), true)
  assert_eq(function.value.as_int(), 5)
}

test "内置函数表：结果类别与 helper 名集中管理" {
  assert_eq(@mb-dsl-compiler.builtin_result_category("first"), "element")
  assert_eq(@mb-dsl-compiler.builtin_result_category("last"), "element")
  assert_eq(@mb-dsl-compiler.builtin_result_category("len"), "int")
  assert_eq(@mb-dsl-compiler.builtin_helper_name("len"), "mb_len_generic")
  assert_eq(@mb-dsl-compiler.builtin_string_helper_name("len"), "mb_len_string")
  assert_eq(@mb-dsl-compiler.builtin_string_helper_name("first"), "")

  let first_code = @mb-dsl-compiler.generate_source("first([7, 8])")
  assert_eq(first_code.contains("mb_first_generic"), true)
  assert_eq(first_code.contains("fn[T] mb_first_generic"), true)
  let last_code = @mb-dsl-compiler.generate_source("last([\"a\", \"b\"])")
  assert_eq(last_code.contains("mb_last_generic"), true)
}

test "第六阶段：数组与注解的解析、格式化和代码生成" {
  let tokens = @mb-dsl-compiler.tokenize("[1, 2]")
  assert_eq(tokens[0].kind == @mb-dsl-compiler.TokenKind::array_start(), true)
  assert_eq(tokens[4].kind == @mb-dsl-compiler.TokenKind::array_end(), true)

  let formatted = @mb-dsl-compiler.format_source("[1,2]", @mb-dsl-compiler.FormatOptions::compact())
  assert_eq(formatted, "[1,2]")

  let code = @mb-dsl-compiler.generate_source("len([1, 2])")
  assert_eq(code.contains("fn[T] mb_len_generic"), true)
  assert_eq(code.contains("mb_len_generic([1, 2])"), true)

  let sum_code = @mb-dsl-compiler.generate_source("sum_array([1, 2])")
  assert_eq(sum_code.contains("fn mb_sum_array"), true)
}

test "第六阶段：数组与注解诊断" {
  let report = @mb-dsl-compiler.semantic_check(@mb-dsl-compiler.parse("[1, true]"))
  assert_eq(report.has_errors(), true)
  assert_eq(report.at(0).code, "E022")

  let unknown = @mb-dsl-compiler.parse_with_diagnostics("let x : Number = 1")
  assert_eq(unknown.diagnostics.format_all().contains("E020"), true)

  let unmatched = @mb-dsl-compiler.compile("[1, 2", @mb-dsl-compiler.CompileConfig::default())
  assert_eq(unmatched.success(), false)
  assert_eq(unmatched.diagnostics.format_all().contains("E023"), true)

  assert_eq(@mb-dsl-compiler.render_diagnostic_catalog().contains("E021"), true)
  assert_eq(@mb-dsl-compiler.DiagnosticCode::from_text("E023").description().contains("bracket"), true)
}

test "第六阶段：数组在优化与遍历中的覆盖" {
  let array = @mb-dsl-compiler.Expr::array([
    @mb-dsl-compiler.Expr::num(1),
    @mb-dsl-compiler.Expr::variable("x"),
  ])
  assert_eq(@mb-dsl-compiler.is_literal(array), true)
  assert_eq(@mb-dsl-compiler.node_count(array), 3)
  assert_eq(@mb-dsl-compiler.variables_in(array).length(), 1)
  assert_eq(@mb-dsl-compiler.is_constant(array), false)
}

test "第七阶段：Array[T] 元素类型" {
  let config = @mb-dsl-compiler.CompileConfig::default()

  let int_array = @mb-dsl-compiler.compile("let xs : Array[Int] = [1, 2]; len(xs)", config)
  assert_eq(int_array.success(), true)
  assert_eq(int_array.value.as_int(), 2)

  let string_array = @mb-dsl-compiler.compile("let xs : Array[String] = [\"a\", \"b\"]; first(xs)", config)
  assert_eq(string_array.success(), true)
  assert_eq(string_array.value.to_text(), "a")

  let nested = @mb-dsl-compiler.compile("let xs : Array[Array[Int]] = [[1], [2]]; len(xs)", config)
  assert_eq(nested.success(), true)
  assert_eq(nested.value.as_int(), 2)

  let empty = @mb-dsl-compiler.compile("let xs : Array[Int] = []; len(xs)", config)
  assert_eq(empty.success(), true)
  assert_eq(empty.value.as_int(), 0)

  let mismatch = @mb-dsl-compiler.compile("let xs : Array[Int] = [\"a\"]", config)
  assert_eq(mismatch.success(), false)
  assert_eq(mismatch.diagnostics.format_all().contains("E021"), true)

  let mixed = @mb-dsl-compiler.compile("[1, \"a\"]", config)
  assert_eq(mixed.success(), false)
  assert_eq(mixed.diagnostics.format_all().contains("E022"), true)
}

test "第七阶段：函数返回类型注解" {
  let config = @mb-dsl-compiler.CompileConfig::default()

  let valid = @mb-dsl-compiler.compile("fn add(x : Int, y : Int) -> Int = x + y; add(2, 3)", config)
  assert_eq(valid.success(), true)
  assert_eq(valid.value.as_int(), 5)

  let forward = @mb-dsl-compiler.compile("get(); fn get() -> Int = 7", config)
  assert_eq(forward.success(), true)
  assert_eq(forward.value.as_int(), 7)

  let mismatch = @mb-dsl-compiler.compile("fn bad(x : Int) -> Bool = x; bad(1)", config)
  assert_eq(mismatch.success(), false)
  assert_eq(mismatch.diagnostics.format_all().contains("E024"), true)

  let formatted = @mb-dsl-compiler.format_source(
    "fn add(x : Int) -> Int = x",
    @mb-dsl-compiler.FormatOptions::default(),
  )
  assert_eq(formatted.contains("-> Int"), true)
}

test "第七阶段：严格注解阻止 Unknown 渗透" {
  let result = @mb-dsl-compiler.compile(
    "let x : Int = pick(1); fn pick(y) = y",
    @mb-dsl-compiler.CompileConfig::default(),
  )
  assert_eq(result.success(), false)
  assert_eq(result.diagnostics.format_all().contains("E021"), true)

  assert_eq(@mb-dsl-compiler.DiagnosticCode::from_text("E024").description().contains("return"), true)
  assert_eq(@mb-dsl-compiler.render_diagnostic_catalog().contains("E024"), true)
}

test "第七阶段：Array[String] 与返回注解的代码生成" {
  let code = @mb-dsl-compiler.generate_source(
    "fn firstString(xs : Array[String]) -> String = first(xs); let xs : Array[String] = [\"a\", \"b\"]; firstString(xs)",
  )
  assert_eq(code.contains("fn[T] mb_first_generic"), true)
  assert_eq(code.contains("mb_first_generic(xs)"), true)
  assert_eq(code.contains("fn firstString(xs : Array[String]) -> String"), true)
  assert_eq(code.contains("let xs : Array[String] = [\"a\", \"b\"]"), true)
}

test "第八阶段：module/import/pub 语法解析" {
  let program = @mb-dsl-compiler.parse_program(
    "module main; import helpers; pub fn double(x : Int) -> Int = x * 2; let y = 3",
  )
  assert_eq(program.module_name, "main")
  assert_eq(program.has_module(), true)
  assert_eq(program.imports.length(), 1)
  assert_eq(program.imports[0], "helpers")
  assert_eq(program.stmts.length(), 2)
  assert_eq(program.exports.length(), 1)
  assert_eq(program.is_export("double"), true)
  assert_eq(program.is_export("y"), false)

  let legacy = @mb-dsl-compiler.parse("let x = 1; x")
  assert_eq(legacy.length(), 2)
}

test "第八阶段：模块声明与 pub 位置诊断" {
  let bad = @mb-dsl-compiler.parse_program_with_diagnostics("module; pub 1")
  let text = bad.diagnostics.format_all()
  assert_eq(text.contains("E026"), true)
  assert_eq(text.contains("E025"), true)
  assert_eq(text.contains("broken.dsl"), false)
}

test "第八阶段：模块图依赖与拓扑排序" {
  let sources = [
    @mb-dsl-compiler.SourceFile::new(
      "main.dsl",
      "module main; import util; base() + 2",
    ),
    @mb-dsl-compiler.SourceFile::new(
      "util.dsl",
      "module util; pub fn base() = 40",
    ),
  ]
  let graph = @mb-dsl-compiler.build_module_graph(sources)
  assert_eq(graph.success(), true)
  assert_eq(graph.len(), 2)
  assert_eq(graph.unit_at(0).name, "util")
  assert_eq(graph.unit_at(1).name, "main")
  match graph.find("main") {
    Some(unit) => assert_eq(unit.file, "main.dsl")
    None => assert_eq(false, true)
  }
}

test "第八阶段：从带路径文件推导模块名" {
  let graph = @mb-dsl-compiler.build_module_graph([
    @mb-dsl-compiler.SourceFile::new("src/nested/util.dsl", "let x = 1"),
    @mb-dsl-compiler.SourceFile::new("lib\\win\\helper.dsl", "let y = 2"),
  ])
  assert_eq(graph.len(), 2)
  match graph.find("util") {
    Some(unit) => assert_eq(unit.file, "src/nested/util.dsl")
    None => assert_eq(false, true)
  }
  match graph.find("helper") {
    Some(unit) => assert_eq(unit.file, "lib\\win\\helper.dsl")
    None => assert_eq(false, true)
  }
}

test "第八阶段：模块图错误诊断" {
  let duplicate = @mb-dsl-compiler.build_module_graph([
    @mb-dsl-compiler.SourceFile::new("a.dsl", "module same; let x = 1"),
    @mb-dsl-compiler.SourceFile::new("b.dsl", "module same; let y = 2"),
  ])
  assert_eq(duplicate.diagnostics.format_all().contains("E030"), true)

  let unknown = @mb-dsl-compiler.build_module_graph([
    @mb-dsl-compiler.SourceFile::new("main.dsl", "module main; import missing; let x = 1"),
  ])
  assert_eq(unknown.diagnostics.format_all().contains("E031"), true)

  let cycle = @mb-dsl-compiler.build_module_graph([
    @mb-dsl-compiler.SourceFile::new("a.dsl", "module a; import b; let x = 1"),
    @mb-dsl-compiler.SourceFile::new("b.dsl", "module b; import a; let y = 2"),
  ])
  assert_eq(cycle.diagnostics.format_all().contains("E032"), true)

  let broken = @mb-dsl-compiler.build_module_graph([
    @mb-dsl-compiler.SourceFile::new("broken.dsl", "let x : Number = 1"),
  ])
  assert_eq(broken.diagnostics.format_all().contains("broken.dsl"), true)
}

test "第八阶段：多文件合并编译" {
  let sources = [
    @mb-dsl-compiler.SourceFile::new(
      "util.dsl",
      "module util; pub fn base() = 40",
    ),
    @mb-dsl-compiler.SourceFile::new(
      "main.dsl",
      "module main; import util; base() + 2",
    ),
  ]
  let project = @mb-dsl-compiler.build_project(
    sources,
    "main",
    @mb-dsl-compiler.CompileConfig::default(),
  )
  assert_eq(project.result.success(), true)
  assert_eq(project.result.value.as_int(), 42)
  assert_eq(project.graph.len(), 2)
  assert_eq(project.result.code.contains("fn base()"), true)

  let missing = @mb-dsl-compiler.build_project(
    [@mb-dsl-compiler.SourceFile::new("util.dsl", "module util; let x = 1")],
    "main",
    @mb-dsl-compiler.CompileConfig::default(),
  )
  assert_eq(missing.result.diagnostics.format_all().contains("E033"), true)
}

test "第八阶段：模块可见性强制" {
  let hidden = @mb-dsl-compiler.build_project(
    [
      @mb-dsl-compiler.SourceFile::new("util.dsl", "module util; fn base() = 40"),
      @mb-dsl-compiler.SourceFile::new("main.dsl", "module main; import util; base() + 2"),
    ],
    "main",
    @mb-dsl-compiler.CompileConfig::default(),
  )
  assert_eq(hidden.result.diagnostics.format_all().contains("E039"), true)
  assert_eq(hidden.result.success(), false)

  let no_import = @mb-dsl-compiler.build_project(
    [
      @mb-dsl-compiler.SourceFile::new("util.dsl", "module util; pub fn base() = 40"),
      @mb-dsl-compiler.SourceFile::new("main.dsl", "module main; base() + 2"),
    ],
    "main",
    @mb-dsl-compiler.CompileConfig::default(),
  )
  assert_eq(no_import.result.diagnostics.format_all().contains("E039"), true)

  let allowed = @mb-dsl-compiler.build_project(
    [
      @mb-dsl-compiler.SourceFile::new("util.dsl", "module util; pub fn base() = 40"),
      @mb-dsl-compiler.SourceFile::new("main.dsl", "module main; import util; base() + 2"),
    ],
    "main",
    @mb-dsl-compiler.CompileConfig::default(),
  )
  assert_eq(allowed.result.diagnostics.format_all().contains("E039"), false)
  assert_eq(allowed.result.success(), true)
  assert_eq(allowed.result.value.as_int(), 42)

  assert_eq(@mb-dsl-compiler.render_diagnostic_catalog().contains("E039"), true)
  assert_eq(
    @mb-dsl-compiler.DiagnosticCode::from_text("E039").description().contains("import"),
    true,
  )
}

test "模块系统：只合并入口可达的模块" {
  let sources = [
    @mb-dsl-compiler.SourceFile::new("main.dsl", "module main; import util; base() + 2"),
    @mb-dsl-compiler.SourceFile::new("util.dsl", "module util; pub fn base() = 40"),
    @mb-dsl-compiler.SourceFile::new("orphan.dsl", "module orphan; let unused = 99"),
  ]
  let graph = @mb-dsl-compiler.build_module_graph(sources)
  assert_eq(graph.success(), true)
  assert_eq(graph.len(), 3)
  let merged = @mb-dsl-compiler.merge_program(graph, "main")
  assert_eq(merged.program.stmts.length(), 2)
  assert_eq(merged.file_ranges.length(), 2)
  assert_eq(merged.file_ranges[0].file, "util.dsl")
  assert_eq(merged.file_ranges[1].file, "main.dsl")
}

test "模块系统：检测多个可达模块的重复符号" {
  let sources = [
    @mb-dsl-compiler.SourceFile::new(
      "main.dsl",
      "module main; import alpha; import beta; alpha_only()",
    ),
    @mb-dsl-compiler.SourceFile::new(
      "alpha.dsl",
      "module alpha; pub fn alpha_only() = 1; pub fn shared() = 10",
    ),
    @mb-dsl-compiler.SourceFile::new(
      "beta.dsl",
      "module beta; pub fn shared() = 20",
    ),
  ]
  let project = @mb-dsl-compiler.build_project(
    sources,
    "main",
    @mb-dsl-compiler.CompileConfig::default(),
  )
  let text = project.result.diagnostics.format_all()
  assert_eq(text.contains("E040"), true)
  assert_eq(text.contains("symbol 'shared'"), true)
  assert_eq(project.result.success(), false)
  assert_eq(@mb-dsl-compiler.render_diagnostic_catalog().contains("E040"), true)
  assert_eq(
    @mb-dsl-compiler.DiagnosticCode::from_text("E040").description().contains("reachable"),
    true,
  )
}

test "模块系统：不可达模块的重复符号不误报" {
  let sources = [
    @mb-dsl-compiler.SourceFile::new("main.dsl", "module main; let x = 1"),
    @mb-dsl-compiler.SourceFile::new("a.dsl", "module a; fn shared() = 1"),
    @mb-dsl-compiler.SourceFile::new("b.dsl", "module b; fn shared() = 2"),
  ]
  let project = @mb-dsl-compiler.build_project(
    sources,
    "main",
    @mb-dsl-compiler.CompileConfig::default(),
  )
  assert_eq(project.result.diagnostics.format_all().contains("E040"), false)
}

test "模块系统：依赖模块诊断保留来源文件" {
  let sources = [
    @mb-dsl-compiler.SourceFile::new("main.dsl", "module main; import util; base()"),
    @mb-dsl-compiler.SourceFile::new("util.dsl", "module util; pub fn base() = 1 + true"),
  ]
  let project = @mb-dsl-compiler.build_project(
    sources,
    "main",
    @mb-dsl-compiler.CompileConfig::default(),
  )
  let text = project.result.diagnostics.format_all()
  assert_eq(text.contains("E102"), true)
  assert_eq(text.contains("util.dsl"), true)
  assert_eq(project.result.success(), false)
}

test "模块系统：入口模块诊断位置相对于其自身源码" {
  let main_source = "module main; import util; let x = 1 + true"
  let sources = [
    @mb-dsl-compiler.SourceFile::new("util.dsl", "module util; pub fn base() = 40"),
    @mb-dsl-compiler.SourceFile::new("main.dsl", main_source),
  ]
  let project = @mb-dsl-compiler.build_project(
    sources,
    "main",
    @mb-dsl-compiler.CompileConfig::default(),
  )
  let bag = project.result.diagnostics
  let mut found = false
  let mut i = 0
  while i < bag.len() {
    let d = bag.at(i)
    if d.code == "E102" {
      found = true
      assert_eq(d.file, "main.dsl")
      assert_eq(d.position < main_source.length(), true)
    }
    i += 1
  }
  assert_eq(found, true)
}

test "第八阶段：CLI build 解析与模块错误码" {
  match @mb-dsl-compiler.parse_cli(["build", "./src", "app", "--json"]) {
    Some(request) => {
      assert_eq(request.command.name(), "build")
      assert_eq(request.expression, "./src")
      assert_eq(request.entry, "app")
      assert_eq(request.output.name(), "json")
    }
    None => assert_eq(false, true)
  }
  match @mb-dsl-compiler.parse_cli(["build", "./src"]) {
    Some(request) => assert_eq(request.entry, "main")
    None => assert_eq(false, true)
  }
  assert_eq(@mb-dsl-compiler.render_diagnostic_catalog().contains("E032"), true)
  assert_eq(
    @mb-dsl-compiler.DiagnosticCode::from_text("E030").description().contains("duplicate"),
    true,
  )
}

test "错误码目录：所有诊断码可往返解析" {
  let codes = @mb-dsl-compiler.DiagnosticCode::all()
  assert_eq(codes.length(), 42)
  for code in codes {
    let text = code.text()
    assert_eq(text.length() > 0, true)
    assert_eq(@mb-dsl-compiler.DiagnosticCode::from_text(text) == code, true)
    assert_eq(code.description().length() > 0, true)
    assert_eq(@mb-dsl-compiler.render_diagnostic_catalog().contains(text), true)
  }
}

test "第九阶段：REPL 会话变量与函数持久化" {
  let session = @mb-dsl-compiler.ReplSession::new()

  let first = session.eval("let x = 21")
  assert_eq(first.success(), true)
  assert_eq(first.binding_name, "x")
  assert_eq(first.value_text(), "21")
  assert_eq(session.binding_count(), 1)

  let second = session.eval("x * 2")
  assert_eq(second.success(), true)
  assert_eq(second.value_text(), "42")
  assert_eq(session.binding_count(), 1)

  let third = session.eval("fn double(y) = y * 2")
  assert_eq(third.success(), true)
  assert_eq(third.function_name, "double")
  assert_eq(session.function_count(), 1)

  let fourth = session.eval("double(x)")
  assert_eq(fourth.success(), true)
  assert_eq(fourth.value_text(), "42")

  assert_eq(session.has_binding("x"), true)
  assert_eq(session.has_function("double"), true)
  assert_eq(session.binding_text("x"), "21")
  assert_eq(session.type_of_source("x"), "Int")
}

test "第九阶段：REPL 失败输入不污染会话" {
  let session = @mb-dsl-compiler.ReplSession::new()
  let _ = session.eval("let x = 5")

  let failed = session.eval("let y = missing + 1")
  assert_eq(failed.success(), false)
  assert_eq(failed.diagnostics_text().contains("E001"), true)
  assert_eq(session.binding_count(), 1)
  assert_eq(session.has_binding("y"), false)

  let syntax = session.eval("let = 3")
  assert_eq(syntax.success(), false)
  assert_eq(session.binding_count(), 1)

  session.clear()
  assert_eq(session.binding_count(), 0)
  assert_eq(session.function_count(), 0)
  assert_eq(session.has_binding("x"), false)
}

test "第九阶段：REPL 多行输入失败整体回滚" {
  let session = @mb-dsl-compiler.ReplSession::new()
  let failed = session.eval("let keep = 1; let drop = missing + 1")
  assert_eq(failed.success(), false)
  assert_eq(failed.diagnostics_text().contains("E001"), true)
  assert_eq(session.binding_count(), 0)
  assert_eq(session.has_binding("keep"), false)
  assert_eq(session.has_binding("drop"), false)

  let ok = session.eval("let keep = 1; let other = keep + 1; other")
  assert_eq(ok.success(), true)
  assert_eq(session.binding_count(), 2)
}

test "第九阶段：REPL 命令解析与渲染" {
  match @mb-dsl-compiler.parse_repl_command("  :help  ") {
    Help => assert_eq(true, true)
    _ => assert_eq(false, true)
  }
  match @mb-dsl-compiler.parse_repl_command(":type 1 + 2") {
    Type(expr) => assert_eq(expr, "1 + 2")
    _ => assert_eq(false, true)
  }
  match @mb-dsl-compiler.parse_repl_command(":quit") {
    Quit => assert_eq(true, true)
    _ => assert_eq(false, true)
  }
  match @mb-dsl-compiler.parse_repl_command(":clear") {
    Clear => assert_eq(true, true)
    _ => assert_eq(false, true)
  }
  match @mb-dsl-compiler.parse_repl_command(":env") {
    Env => assert_eq(true, true)
    _ => assert_eq(false, true)
  }
  match @mb-dsl-compiler.parse_repl_command(":nope") {
    Unknown(_) => assert_eq(true, true)
    _ => assert_eq(false, true)
  }
  match @mb-dsl-compiler.parse_repl_command("let a = 1") {
    Input(source) => assert_eq(source, "let a = 1")
    _ => assert_eq(false, true)
  }

  let session = @mb-dsl-compiler.ReplSession::new()
  assert_eq(@mb-dsl-compiler.render_repl_env(session).contains("no bindings"), true)
  assert_eq(@mb-dsl-compiler.repl_help_text().contains(":type"), true)
  assert_eq(@mb-dsl-compiler.repl_banner().contains("REPL"), true)

  let outcome = session.eval("let n = 7")
  assert_eq(@mb-dsl-compiler.render_repl_outcome(outcome).contains("n = 7"), true)
  let expression = session.eval("n + 1")
  assert_eq(@mb-dsl-compiler.render_repl_outcome(expression).contains("=> 8"), true)
}

test "第九阶段：REPL CLI 命令与 BOM 兼容" {
  match @mb-dsl-compiler.parse_cli(["repl"]) {
    Some(request) => {
      assert_eq(request.command.name(), "repl")
      assert_eq(request.expression, "")
    }
    None => assert_eq(false, true)
  }
  match @mb-dsl-compiler.parse_cli(["repl", "extra"]) {
    Some(_) => assert_eq(false, true)
    None => assert_eq(true, true)
  }

  let session = @mb-dsl-compiler.ReplSession::new()
  let with_bom = session.eval("\u{feff}let b = 9")
  assert_eq(with_bom.success(), true)
  assert_eq(session.binding_text("b"), "9")
  match @mb-dsl-compiler.parse_repl_command("\u{feff}:env") {
    Env => assert_eq(true, true)
    _ => assert_eq(false, true)
  }
}

test "第十阶段：struct 声明、构造与字段访问" {
  let config = @mb-dsl-compiler.CompileConfig::default()
  let source = "struct Point { x: Int, y: Int }; let p = Point { x: 1, y: 2 }; p.y"
  let result = @mb-dsl-compiler.compile(source, config)
  assert_eq(result.success(), true)
  assert_eq(result.value.as_int(), 2)
  assert_eq(result.diagnostics.len(), 0)

  let x = @mb-dsl-compiler.compile(
    "struct Point { x: Int, y: Int }; let p = Point { x: 3, y: 4 }; p.x",
    config,
  )
  assert_eq(x.value.as_int(), 3)

  let nested = @mb-dsl-compiler.compile(
    "struct Point { x: Int, y: Int }; struct Pair { a: Point, b: Point }; let pair = Pair { a: Point { x: 5, y: 6 }, b: Point { x: 7, y: 8 } }; pair.b.x",
    config,
  )
  assert_eq(nested.success(), true)
  assert_eq(nested.value.as_int(), 7)
}

test "第十阶段：struct 类型注解与错误诊断" {
  let config = @mb-dsl-compiler.CompileConfig::default()
  let annotated = @mb-dsl-compiler.compile(
    "struct Point { x: Int }; let p : Point = Point { x: 9 }; p.x",
    config,
  )
  assert_eq(annotated.success(), true)
  assert_eq(annotated.value.as_int(), 9)

  let unknown_field = @mb-dsl-compiler.compile(
    "struct Point { x: Int }; let p = Point { z: 1 }; p.z",
    config,
  )
  assert_eq(unknown_field.success(), false)
  assert_eq(unknown_field.diagnostics.format_all().contains("E036"), true)

  let unknown_struct = @mb-dsl-compiler.compile("let p : Ghost = Ghost { x: 1 }; p.x", config)
  assert_eq(unknown_struct.success(), false)
  assert_eq(unknown_struct.diagnostics.format_all().contains("E035"), true)

  let bad_access = @mb-dsl-compiler.compile("let n = 5; n.x", config)
  assert_eq(bad_access.success(), false)
  assert_eq(bad_access.diagnostics.format_all().contains("E037"), true)
}

test "第十阶段：struct 代码生成、格式化与值渲染" {
  let code = @mb-dsl-compiler.generate_source(
    "struct Point { x: Int, y: Int }; let p = Point { x: 1, y: 2 }; p.x",
  )
  assert_eq(code.contains("struct Point {"), true)
  assert_eq(code.contains("x : Int"), true)
  assert_eq(code.contains("Point::{"), true)
  assert_eq(code.contains("p.x"), true)

  let formatted = @mb-dsl-compiler.format_source(
    "struct Point{x:Int,y:Int};let p=Point{x:1,y:2};p.x",
    @mb-dsl-compiler.FormatOptions::default(),
  )
  assert_eq(formatted.contains("struct Point { x : Int, y : Int }"), true)
  assert_eq(formatted.contains("Point { x: 1, y: 2 }"), true)

  let value = @mb-dsl-compiler.Value::struct_val(
    "Point",
    [("x", @mb-dsl-compiler.Value::int(1)), ("y", @mb-dsl-compiler.Value::int(2))],
  )
  assert_eq(value.to_text().contains("Point {"), true)
  match value.field("y") {
    Some(v) => assert_eq(v.as_int(), 2)
    None => assert_eq(false, true)
  }

  assert_eq(@mb-dsl-compiler.render_diagnostic_catalog().contains("E036"), true)
  assert_eq(
    @mb-dsl-compiler.DiagnosticCode::from_text("E035").description().contains("struct"),
    true,
  )
}

test "第十阶段：struct 在 REPL 中持久化" {
  let session = @mb-dsl-compiler.ReplSession::new()
  let declared = session.eval("struct Point { x: Int, y: Int }")
  assert_eq(declared.success(), true)
  let created = session.eval("let p = Point { x: 10, y: 20 }")
  assert_eq(created.success(), true)
  let accessed = session.eval("p.y")
  assert_eq(accessed.success(), true)
  assert_eq(accessed.value_text(), "20")
  assert_eq(session.type_of_source("p"), "Point")
}

test "第十一阶段：泛型函数定义与调用" {
  let config = @mb-dsl-compiler.CompileConfig::default()
  let identity = @mb-dsl-compiler.compile(
    "fn identity[T](x : T) -> T = x; identity(42)",
    config,
  )
  assert_eq(identity.success(), true)
  assert_eq(identity.value.as_int(), 42)

  let choose = @mb-dsl-compiler.compile(
    "fn choose[T, U](a : T, b : U) -> T = a; choose(7, true)",
    config,
  )
  assert_eq(choose.success(), true)
  assert_eq(choose.value.as_int(), 7)

  let head = @mb-dsl-compiler.compile(
    "fn head[T](xs : Array[T]) -> T = first(xs); head([3, 4, 5])",
    config,
  )
  assert_eq(head.success(), true)
  assert_eq(head.value.as_int(), 3)

  let string_id = @mb-dsl-compiler.compile(
    "fn identity[T](x : T) -> T = x; identity(\"hi\")",
    config,
  )
  assert_eq(string_id.success(), true)
  assert_eq(string_id.value.to_text(), "hi")
}

test "第十一阶段：泛型类型变量兼容与 AST" {
  let program = @mb-dsl-compiler.parse(
    "fn identity[T](x : T) -> T = x",
  )
  assert_eq(program.length(), 1)

  let tvar = @mb-dsl-compiler.TypeAnn::var_("T")
  assert_eq(tvar.name(), "T")
  assert_eq(tvar.is_var(), true)
  assert_eq(@mb-dsl-compiler.TypeAnn::int_type().is_var(), false)

  let var_type = @mb-dsl-compiler.SemanticType::var_("T")
  assert_eq(var_type.name(), "T")
  assert_eq(var_type.compatible(@mb-dsl-compiler.SemanticType::int_type()), true)
  assert_eq(
    @mb-dsl-compiler.SemanticType::int_type().strict_compatible(var_type),
    true,
  )

  let defs = @mb-dsl-compiler.FunctionTable::from_stmts(program)
  match defs.lookup("identity") {
    Some(def) => {
      assert_eq(def.is_generic(), true)
      assert_eq(def.arity(), 1)
    }
    None => assert_eq(false, true)
  }
}

test "第十一阶段：泛型格式化、代码生成与错误码" {
  let formatted = @mb-dsl-compiler.format_source(
    "fn identity[T](x : T) -> T = x",
    @mb-dsl-compiler.FormatOptions::default(),
  )
  assert_eq(formatted.contains("fn identity[T](x : T) -> T = x"), true)

  let code = @mb-dsl-compiler.generate_source(
    "fn identity[T](x : T) -> T = x; identity(42)",
  )
  assert_eq(code.contains("fn[T] identity(x : T) -> T"), true)
  assert_eq(code.contains("identity(42)"), true)

  assert_eq(@mb-dsl-compiler.render_diagnostic_catalog().contains("E038"), true)
  assert_eq(
    @mb-dsl-compiler.DiagnosticCode::from_text("E038").description().contains("generic"),
    true,
  )
}

test "第十一阶段：泛型函数在 REPL 中持久化" {
  let session = @mb-dsl-compiler.ReplSession::new()
  let declared = session.eval("fn identity[T](x : T) -> T = x")
  assert_eq(declared.success(), true)
  assert_eq(declared.function_name, "identity")
  let called = session.eval("identity(99)")
  assert_eq(called.success(), true)
  assert_eq(called.value_text(), "99")
}
