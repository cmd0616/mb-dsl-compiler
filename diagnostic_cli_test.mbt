// 错误码、诊断渲染与 CLI 契约测试。

test "错误码目录：稳定文本与级别" {
  assert_eq(@mb-dsl-compiler.DiagnosticCode::empty_source().text(), "E000")
  assert_eq(@mb-dsl-compiler.DiagnosticCode::undefined_variable().text(), "E001")
  assert_eq(@mb-dsl-compiler.DiagnosticCode::unknown_character().text(), "E002")
  assert_eq(@mb-dsl-compiler.DiagnosticCode::unmatched_parenthesis().text(), "E003")
  assert_eq(@mb-dsl-compiler.DiagnosticCode::zero_literal().text(), "W001")
  assert_eq(@mb-dsl-compiler.DiagnosticCode::division_operation().text(), "I001")
  assert_eq(@mb-dsl-compiler.DiagnosticCode::from_text("MISSING") == @mb-dsl-compiler.DiagnosticCode::internal(), true)
  assert_eq(@mb-dsl-compiler.DiagnosticCode::zero_literal().severity() == @mb-dsl-compiler.Severity::warning(), true)
  assert_eq(@mb-dsl-compiler.DiagnosticCode::empty_source().severity() == @mb-dsl-compiler.Severity::error(), true)
}

test "错误码目录：渲染" {
  let text = @mb-dsl-compiler.render_diagnostic_catalog()
  assert_eq(text.contains("E000"), true)
  assert_eq(text.contains("UNDEFINED_VARIABLE"), true)
  assert_eq(text.contains("I001"), true)
}

test "源码位置：行列计算" {
  let loc = @mb-dsl-compiler.location_at("let x = 1\nx + y", 14)
  assert_eq(loc.line, 2)
  assert_eq(loc.column, 5)
  assert_eq(loc.to_text(), "2:5")
}

test "源码位置：行文本提取" {
  assert_eq(@mb-dsl-compiler.source_line("let x = 1\nx + y", 1), "let x = 1")
  assert_eq(@mb-dsl-compiler.source_line("let x = 1\nx + y", 2), "x + y")
  assert_eq(@mb-dsl-compiler.source_line("let x = 1", 2), "")
}

test "诊断渲染：带源码上下文" {
  let diagnostic = @mb-dsl-compiler.Diagnostic::new(
    @mb-dsl-compiler.Severity::error(),
    "E001",
    "undefined variable: x",
    8,
  )
  let text = @mb-dsl-compiler.render_diagnostic(diagnostic, "let y = 1; x")
  assert_eq(text.contains("E001 error"), true)
  assert_eq(text.contains("undefined variable: x"), true)
  assert_eq(text.contains("1:9"), true)
  assert_eq(text.contains("let y = 1; x"), true)
}

test "诊断渲染：诊断包与简洁格式" {
  let bag = @mb-dsl-compiler.DiagnosticBag::new()
  bag.error("E002", "unknown character: @", 2)
  bag.warning("W001", "zero literal", 4)
  let text = @mb-dsl-compiler.render_diagnostics(bag, "1 @ 0")
  assert_eq(text.contains("E002 error"), true)
  assert_eq(text.contains("W001 warning"), true)
  let compact = @mb-dsl-compiler.render_compact_diagnostics(bag, "1 @ 0")
  assert_eq(compact.contains("@1:3"), true)
  assert_eq(compact.contains("@1:5"), true)
}

test "CLI：默认解析与版本帮助" {
  match @mb-dsl-compiler.parse_cli([]) {
    Some(req) => {
      assert_eq(req.command == @mb-dsl-compiler.CliCommand::eval(), true)
      assert_eq(req.expression, @mb-dsl-compiler.default_expression())
      assert_eq(req.output == @mb-dsl-compiler.OutputFormat::text(), true)
    }
    None => assert_eq(1, 0)
  }
  match @mb-dsl-compiler.parse_cli(["--help"]) {
    Some(req) => assert_eq(req.command == @mb-dsl-compiler.CliCommand::help(), true)
    None => assert_eq(1, 0)
  }
  match @mb-dsl-compiler.parse_cli(["version"]) {
    Some(req) => assert_eq(req.command == @mb-dsl-compiler.CliCommand::version(), true)
    None => assert_eq(1, 0)
  }
  assert_eq(@mb-dsl-compiler.help_text().contains("mb-dsl-compiler"), true)
  assert_eq(@mb-dsl-compiler.version_text() == @mb-dsl-compiler.product_version_text(), true)
}

test "CLI：命令与选项解析" {
  match @mb-dsl-compiler.parse_cli(["check", "x + 1", "--no-optimize", "--json"]) {
    Some(req) => {
      assert_eq(req.command == @mb-dsl-compiler.CliCommand::check(), true)
      assert_eq(req.expression, "x + 1")
      assert_eq(req.no_optimize, true)
      assert_eq(req.no_check, false)
      assert_eq(req.output == @mb-dsl-compiler.OutputFormat::json(), true)
    }
    None => assert_eq(1, 0)
  }
  match @mb-dsl-compiler.parse_cli(["codegen", "1 + 2", "--no-check"]) {
    Some(req) => {
      assert_eq(req.command == @mb-dsl-compiler.CliCommand::codegen(), true)
      assert_eq(req.no_check, true)
      assert_eq(req.no_optimize, false)
    }
    None => assert_eq(1, 0)
  }
}

test "CLI：非法参数" {
  match @mb-dsl-compiler.parse_cli(["eval", "1 + 2", "--unknown"]) {
    Some(_) => assert_eq(1, 0)
    None => assert_eq(1, 1)
  }
  match @mb-dsl-compiler.parse_cli(["eval", "1 + 2", "3 + 4"]) {
    Some(_) => assert_eq(1, 0)
    None => assert_eq(1, 1)
  }
}

test "CLI：编译配置映射" {
  let a = @mb-dsl-compiler.CliRequest::new(
    @mb-dsl-compiler.CliCommand::eval(), "1", true, true,
    @mb-dsl-compiler.OutputFormat::text(),
  )
  assert_eq(@mb-dsl-compiler.config_of(a).do_optimize, false)
  assert_eq(@mb-dsl-compiler.config_of(a).do_check, false)
  let b = @mb-dsl-compiler.CliRequest::new(
    @mb-dsl-compiler.CliCommand::eval(), "1", true, false,
    @mb-dsl-compiler.OutputFormat::text(),
  )
  assert_eq(@mb-dsl-compiler.config_of(b).do_optimize, true)
  assert_eq(@mb-dsl-compiler.config_of(b).do_check, false)
  let c = @mb-dsl-compiler.CliRequest::new(
    @mb-dsl-compiler.CliCommand::eval(), "1", false, true,
    @mb-dsl-compiler.OutputFormat::text(),
  )
  assert_eq(@mb-dsl-compiler.config_of(c).do_optimize, false)
  assert_eq(@mb-dsl-compiler.config_of(c).do_check, true)
}

test "CLI：JSON 输出可被真实解析器读取" {
  let req = @mb-dsl-compiler.CliRequest::new(
    @mb-dsl-compiler.CliCommand::eval(), "\"a\\\\b\"", false, false,
    @mb-dsl-compiler.OutputFormat::json(),
  )
  let json = @mb-dsl-compiler.render_result(req, @mb-dsl-compiler.compile(req.expression, @mb-dsl-compiler.config_of(req)))
  let parsed = try @json.parse(json) catch {
    err => fail("CLI JSON should be valid: " + err.to_string())
  }
  match parsed {
    Object(map) => {
      assert_eq(map.get("command") == Some(Json::string("eval")), true)
      assert_eq(map.get("success") == Some(Json::boolean(true)), true)
      assert_eq(map.get("code") is Some(_), true)
    }
    _ => fail("CLI JSON should be an object")
  }
}

test "CLI：结果渲染" {
  let req = @mb-dsl-compiler.CliRequest::new(
    @mb-dsl-compiler.CliCommand::codegen(), "1 + 2", false, false,
    @mb-dsl-compiler.OutputFormat::text(),
  )
  let result = @mb-dsl-compiler.compile(req.expression, @mb-dsl-compiler.config_of(req))
  let text = @mb-dsl-compiler.render_result(req, result)
  assert_eq(text.contains("command: codegen"), true)
  assert_eq(text.contains("value: 3"), true)
  assert_eq(text.contains("fn main"), true)

  let json_req = @mb-dsl-compiler.CliRequest::new(
    @mb-dsl-compiler.CliCommand::eval(), "1 + 2", false, false,
    @mb-dsl-compiler.OutputFormat::json(),
  )
  let json = @mb-dsl-compiler.render_result(json_req, @mb-dsl-compiler.compile(json_req.expression, @mb-dsl-compiler.config_of(json_req)))
  assert_eq(json.contains("\"success\":true"), true)
  assert_eq(json.contains("\"value\":\"3\""), true)
  assert_eq(@mb-dsl-compiler.render_cli_error("bad args").contains("ECLI"), true)
}
