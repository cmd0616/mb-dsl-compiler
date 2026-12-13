// 第三阶段：语义正确性与类型规则测试。

test "语义类型：基础表达式" {
  assert_eq(@mb-dsl-compiler.semantic_check(@mb-dsl-compiler.parse("1 + 2")).has_errors(), false)
  assert_eq(@mb-dsl-compiler.semantic_check(@mb-dsl-compiler.parse("1 > 0")).has_errors(), false)
  assert_eq(@mb-dsl-compiler.SemanticType::int_type().name(), "Int")
  assert_eq(@mb-dsl-compiler.SemanticType::bool_type().name(), "Bool")
  assert_eq(@mb-dsl-compiler.SemanticType::unknown().name(), "Unknown")
  assert_eq(@mb-dsl-compiler.SemanticType::int_type().compatible(@mb-dsl-compiler.SemanticType::unknown()), true)
  assert_eq(@mb-dsl-compiler.SemanticType::int_type().compatible(@mb-dsl-compiler.SemanticType::bool_type()), false)
}

test "语义检查：未定义变量" {
  let report = @mb-dsl-compiler.semantic_check(@mb-dsl-compiler.parse("x + 1"))
  assert_eq(report.has_errors(), true)
  assert_eq(report.at(0).code, "E001")
  assert_eq(report.format().contains("undefined variable: x"), true)
}

test "语义检查：常量除零" {
  let report = @mb-dsl-compiler.semantic_check(@mb-dsl-compiler.parse("10 / 0"))
  assert_eq(report.has_errors(), true)
  assert_eq(report.at(0).code, "E103")
  assert_eq(report.format().contains("division by zero"), true)
}

test "语义检查：if 条件必须是 Bool" {
  let stmts = [@mb-dsl-compiler.Stmt::expr_stmt(@mb-dsl-compiler.Expr::if_expr(
    @mb-dsl-compiler.Expr::num(1),
    @mb-dsl-compiler.Expr::num(10),
    @mb-dsl-compiler.Expr::num(20),
  ))]
  let report = @mb-dsl-compiler.semantic_check(stmts)
  assert_eq(report.has_errors(), true)
  assert_eq(report.at(0).code, "E104")
  assert_eq(report.format().contains("expects Bool"), true)
}

test "语义检查：分支类型必须一致" {
  let stmts = [@mb-dsl-compiler.Stmt::expr_stmt(@mb-dsl-compiler.Expr::if_expr(
    @mb-dsl-compiler.Expr::bool(true),
    @mb-dsl-compiler.Expr::num(1),
    @mb-dsl-compiler.Expr::bool(false),
  ))]
  let report = @mb-dsl-compiler.semantic_check(stmts)
  assert_eq(report.has_errors(), true)
  assert_eq(report.at(0).code, "E105")
}

test "语义检查：二元运算类型规则" {
  let stmts = [@mb-dsl-compiler.Stmt::expr_stmt(@mb-dsl-compiler.Expr::binary(
    "+",
    @mb-dsl-compiler.Expr::bool(true),
    @mb-dsl-compiler.Expr::num(1),
  ))]
  let report = @mb-dsl-compiler.semantic_check(stmts)
  assert_eq(report.has_errors(), true)
  assert_eq(report.at(0).code, "E101")
}

test "带诊断求值：未定义变量不再静默为 0" {
  let outcome = @mb-dsl-compiler.eval_value_stmts_with_diagnostics(
    @mb-dsl-compiler.parse("x + 1"),
    @mb-dsl-compiler.SourceMap::from_source("x + 1"),
  )
  assert_eq(outcome.success(), false)
  assert_eq(outcome.diagnostics.at(0).code, "E001")
  assert_eq(outcome.diagnostics.at(0).position, 0)
}

test "带诊断求值：除零" {
  let src = "let x = 0; 10 / x"
  let outcome = @mb-dsl-compiler.eval_value_stmts_with_diagnostics(
    @mb-dsl-compiler.parse(src),
    @mb-dsl-compiler.SourceMap::from_source(src),
  )
  assert_eq(outcome.success(), false)
  assert_eq(outcome.diagnostics.format_all().contains("E103"), true)
  let location = @mb-dsl-compiler.location_at(src, outcome.diagnostics.at(0).position)
  assert_eq(location.line, 1)
  assert_eq(location.column, 12)
}

test "带诊断求值：Bool 类型不被当作 Int 运算" {
  let stmts = [@mb-dsl-compiler.Stmt::expr_stmt(@mb-dsl-compiler.Expr::binary(
    "+",
    @mb-dsl-compiler.Expr::bool(true),
    @mb-dsl-compiler.Expr::num(1),
  ))]
  let outcome = @mb-dsl-compiler.eval_value_stmts_with_diagnostics(stmts, @mb-dsl-compiler.SourceMap::new())
  assert_eq(outcome.success(), false)
  assert_eq(outcome.diagnostics.format_all().contains("E101"), true)
  assert_eq(outcome.value.as_int(), 0)
}

test "编译入口：语义错误进入结果" {
  let result = @mb-dsl-compiler.compile("let x = 1 / 0; x", @mb-dsl-compiler.CompileConfig::default())
  assert_eq(result.success(), false)
  assert_eq(result.diagnostics.format_all().contains("E103"), true)
  let lint_result = @mb-dsl-compiler.lint("y * 2")
  assert_eq(lint_result.format_all().contains("E001"), true)
}

test "保类型优化：比较折叠为 Bool" {
  let (stmts, _) = @mb-dsl-compiler.optimize_source("1 > 0")
  assert_eq(stmts.length(), 1)
  match stmts[0] {
    ExprStmt(expr) => match expr {
      BoolLit(b) => assert_eq(b, true)
      _ => assert_eq(1, 0)
    }
    _ => assert_eq(1, 0)
  }
}

test "诊断合并：去重" {
  let a = @mb-dsl-compiler.DiagnosticBag::new()
  let d = @mb-dsl-compiler.Diagnostic::new(
    @mb-dsl-compiler.Severity::error(), "E001", "undefined variable: x", 0,
  )
  let b = @mb-dsl-compiler.DiagnosticBag::new()
  b.add(d)
  a.merge(b)
  a.merge(b)
  assert_eq(a.len(), 1)
}

test "错误码目录：语义错误码" {
  let catalog = @mb-dsl-compiler.render_diagnostic_catalog()
  assert_eq(catalog.contains("E101"), true)
  assert_eq(catalog.contains("E106"), true)
  assert_eq(@mb-dsl-compiler.DiagnosticCode::from_text("E103") == @mb-dsl-compiler.DiagnosticCode::division_by_zero(), true)
  assert_eq(@mb-dsl-compiler.render_type_rules().contains("if"), true)
}
