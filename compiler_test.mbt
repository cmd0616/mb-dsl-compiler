// mb-dsl-compiler 单元测试

test "词法分析：数字与标识符" {
  let tokens = tokenize("123 abc")
  assert_eq(tokens.length(), 3)
  assert_eq(tokens[0].kind == TokenKind::number(), true)
  assert_eq(tokens[1].kind == TokenKind::ident(), true)
  assert_eq(tokens[2].kind == TokenKind::eof(), true)
}

test "词法分析：运算符与关键字" {
  let tokens = tokenize("let x = 1 + 2")
  assert_eq(tokens.length(), 7)
}

test "场景一：算术表达式求值" {
  assert_eq(eval_source("1 + 2 * 3"), 7)
  assert_eq(eval_source("(1 + 2) * 3"), 9)
  assert_eq(eval_source("10 - 4 / 2"), 8)
}

test "场景二：变量绑定与语句" {
  assert_eq(eval_source("let x = 5; x + 1"), 6)
  assert_eq(eval_source("let a = 2; let b = 3; a * b"), 6)
}

test "场景三：条件表达式" {
  assert_eq(eval_source("if 1 > 0 then 10 else 20"), 10)
  assert_eq(eval_source("if 1 < 0 then 10 else 20"), 20)
}

test "静态检查：未定义变量" {
  let stmts = parse("x + 1")
  let report = check(stmts)
  assert_eq(report.len() > 0, true)
}

test "代码生成：输出 MoonBit 源码" {
  let code = generate_source("let x = 1 + 2")
  assert_eq(code.contains("fn main()"), true)
  assert_eq(code.contains("let x"), true)
  assert_eq(code.contains("+"), true)
}

test "完整管线：解析到求值" {
  let source = "let n = 2 + 3 * 4; if n > 10 then n else 0"
  assert_eq(eval_source(source), 14)
}

test "值类型系统：构造与类型查询" {
  let i = Value::int(42)
  let b = Value::bool(true)
  let s = Value::string("hello")
  assert_eq(i.kind() == ValueKind::int_type(), true)
  assert_eq(b.kind() == ValueKind::bool_type(), true)
  assert_eq(s.kind() == ValueKind::string_type(), true)
  assert_eq(i.to_text(), "42")
  assert_eq(s.to_text(), "hello")
}

test "值类型系统：数组与相等比较" {
  let arr = Value::array([Value::int(1), Value::int(2)])
  assert_eq(arr.kind() == ValueKind::array_type(), true)
  assert_eq(arr.to_text(), "[1, 2]")
  assert_eq(Value::equal(arr, Value::array([Value::int(1), Value::int(2)])), true)
  assert_eq(Value::equal(arr, Value::array([Value::int(2)])), false)
}

test "内置函数：数学与数组操作" {
  assert_eq(abs_int(-7), 7)
  assert_eq(max_int(3, 9), 9)
  assert_eq(min_int(3, 9), 3)
  assert_eq(sum_array([1, 2, 3]), 6)
  assert_eq(max_array([4, 1, 7]), 7)
  assert_eq(reverse_array([1, 2, 3])[0], 3)
  assert_eq(is_even(4), true)
  assert_eq(pow_int(2, 5), 32)
}

test "内置函数表：注册与查询" {
  let table = BuiltinTable::new()
  assert_eq(table.has("abs"), true)
  assert_eq(table.has("unknown"), false)
  assert_eq(table.count(), 7)
  assert_eq(table.at(0), "abs")
}

test "诊断系统：级别与收集" {
  let bag = DiagnosticBag::new()
  bag.error("E001", "test error", 5)
  bag.warning("W001", "test warning", 10)
  assert_eq(bag.len(), 2)
  assert_eq(bag.error_count(), 1)
  assert_eq(bag.has_errors(), true)
  assert_eq(bag.at(0).is_error(), true)
  assert_eq(bag.at(1).format().contains("warning"), true)
}

test "常量折叠：算术与比较" {
  let expr = Expr::binary("*", Expr::num(2), Expr::num(3))
  let folded = fold_int(expr)
  match folded {
    Some(n) => assert_eq(n, 6)
    None => assert_eq(1, 0)
  }
  let (stmts, stats) = optimize_source("let x = 2 + 3; x * 4")
  assert_eq(stats.folded > 0, true)
  assert_eq(eval(stmts), 20)
}

test "类型化求值器：Value 结果" {
  assert_eq(eval_value_source("1 + 2").as_int(), 3)
  assert_eq(eval_value_source("if 1 > 0 then 10 else 20").as_int(), 10)
  let (_, bindings) = eval_with_trace(parse("let x = 1 + 2; x * 3"))
  assert_eq(bindings.length(), 2)
  assert_eq(bindings[0].contains("x=3"), true)
}

test "函数表：定义与查询" {
  let table = FunctionTable::new()
  table.register(FunctionDef::new("double", ["x"], Expr::variable("x")))
  assert_eq(table.has("double"), true)
  assert_eq(table.count(), 1)
  assert_eq(table.validate_call("double", 1), true)
  assert_eq(table.validate_call("double", 2), false)
  assert_eq(all_defined(parse("1 + 2"), table), true)
}

test "格式化器：规范化输出" {
  let opts = FormatOptions::default()
  let text = format_source("let x = 1 + 2", opts)
  assert_eq(text.contains("let x"), true)
  assert_eq(text.contains("+"), true)
  let compact = format_source("1 + 2", FormatOptions::compact())
  assert_eq(compact.contains(" "), false)
}

test "AST 遍历：统计与变量收集" {
  let expr = Expr::binary("+", Expr::variable("x"), Expr::num(1))
  let stats = stats_of(expr)
  assert_eq(stats.variables, 1)
  assert_eq(stats.literals, 1)
  assert_eq(stats.operations, 1)
  assert_eq(stats.total(), 3)
  assert_eq(variables_in(expr).length(), 1)
  assert_eq(has_variable(expr, "x"), true)
  assert_eq(is_constant(expr), false)
  assert_eq(depth_of(expr), 2)
  let replaced = substitute(expr, "x", Expr::num(5))
  assert_eq(fold_int(replaced) == Some(6), true)
  assert_eq(CompileStage::lex().name(), "lex")
}

test "统一编译入口：配置与结果" {
  let result = compile("let x = 2 + 3", CompileConfig::default())
  assert_eq(result.success(), true)
  assert_eq(result.value.as_int(), 5)
  assert_eq(result.code.contains("fn main"), true)
  assert_eq(quick_eval("3 * 7").as_int(), 21)
  assert_eq(lint("x + 1").has_errors(), true)
  assert_eq(source_complexity("1 + 2") > 0, true)
}
