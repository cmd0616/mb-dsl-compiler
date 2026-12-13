// 第二阶段：Token 位置、解析器诊断与错误恢复测试。

test "Token：源码位置" {
  let tokens = @mb-dsl-compiler.tokenize("let x = 1 + 2")
  assert_eq(tokens[0].kind == @mb-dsl-compiler.TokenKind::number(), false)
  assert_eq(tokens[0].text, "let")
  assert_eq(tokens[0].position, 0)
  assert_eq(tokens[1].position, 4)
  assert_eq(tokens[6].position, 13)
  assert_eq(@mb-dsl-compiler.Token::new(@mb-dsl-compiler.TokenKind::number(), "1").position, 0)
  assert_eq(@mb-dsl-compiler.Token::at(@mb-dsl-compiler.TokenKind::number(), "1", 7).position, 7)
}

test "ParseResult：成功解析无诊断" {
  let result = @mb-dsl-compiler.parse_with_diagnostics("let x = 1 + 2; x * 3")
  assert_eq(result.success(), true)
  assert_eq(result.len(), 2)
  assert_eq(result.diagnostics.len(), 0)
}

test "ParseResult：空输入" {
  let result = @mb-dsl-compiler.parse_tokens_with_diagnostics([])
  assert_eq(result.success(), true)
  assert_eq(result.len(), 0)
  assert_eq(@mb-dsl-compiler.parse_tokens([]).length(), 0)
}

test "错误恢复：缺少分号后继续解析" {
  let result = @mb-dsl-compiler.parse_with_diagnostics("let x = 1 let y = 2 x + y")
  assert_eq(result.diagnostics.has_errors(), true)
  assert_eq(result.diagnostics.at(0).code, "E011")
  assert_eq(result.len(), 3)
}

test "错误恢复：let 缺少标识符" {
  let result = @mb-dsl-compiler.parse_with_diagnostics("let = 1; 2")
  assert_eq(result.diagnostics.has_errors(), true)
  assert_eq(result.diagnostics.at(0).code, "E013")
  assert_eq(result.len(), 2)
}

test "错误恢复：let 缺少赋值号" {
  let result = @mb-dsl-compiler.parse_with_diagnostics("let x 1; x")
  assert_eq(result.diagnostics.has_errors(), true)
  assert_eq(result.diagnostics.at(0).code, "E014")
  assert_eq(result.len(), 2)
}

test "错误恢复：if 缺少 then 与 else" {
  let result = @mb-dsl-compiler.parse_with_diagnostics("if 1 2 3")
  assert_eq(result.diagnostics.has_errors(), true)
  let codes : Array[String] = []
  let mut i = 0
  while i < result.diagnostics.len() {
    codes.push(result.diagnostics.at(i).code)
    i += 1
  }
  assert_eq(codes.contains("E015"), true)
  assert_eq(codes.contains("E016"), true)
  assert_eq(result.len(), 1)
}

test "错误恢复：表达式缺失" {
  let result = @mb-dsl-compiler.parse_with_diagnostics("1 +")
  assert_eq(result.diagnostics.has_errors(), true)
  assert_eq(result.diagnostics.at(0).code, "E010")
  assert_eq(result.len(), 1)
}

test "错误恢复：未知字符不会终止后续解析" {
  let result = @mb-dsl-compiler.parse_with_diagnostics("1 @ 2")
  assert_eq(result.diagnostics.has_errors(), true)
  let codes : Array[String] = []
  let mut i = 0
  while i < result.diagnostics.len() {
    codes.push(result.diagnostics.at(i).code)
    i += 1
  }
  assert_eq(codes.contains("E002"), true)
  assert_eq(result.len(), 2)
}

test "精确诊断：解析错误带源码行列" {
  let result = @mb-dsl-compiler.parse_with_diagnostics("let x = 1\n1 2")
  assert_eq(result.diagnostics.has_errors(), true)
  let diagnostic = result.diagnostics.at(1)
  assert_eq(diagnostic.code, "E011")
  let location = @mb-dsl-compiler.location_at("let x = 1\n1 2", diagnostic.position)
  assert_eq(location.line, 2)
  assert_eq(location.column, 3)
  let rendered = @mb-dsl-compiler.render_diagnostics(result.diagnostics, "let x = 1\n1 2")
  assert_eq(rendered.contains("2:3"), true)
}

test "编译入口：合并解析诊断" {
  let result = @mb-dsl-compiler.compile("let = 1; 2", @mb-dsl-compiler.CompileConfig::default())
  assert_eq(result.success(), false)
  assert_eq(result.diagnostics.format_all().contains("E013"), true)
  assert_eq(@mb-dsl-compiler.lint("let x 1; x").format_all().contains("E014"), true)
}

test "错误码目录：解析阶段错误码" {
  let catalog = @mb-dsl-compiler.render_diagnostic_catalog()
  assert_eq(catalog.contains("E010"), true)
  assert_eq(catalog.contains("E016"), true)
  assert_eq(@mb-dsl-compiler.DiagnosticCode::from_text("E014") == @mb-dsl-compiler.DiagnosticCode::expected_assign(), true)
  assert_eq(@mb-dsl-compiler.DiagnosticCode::from_text("E016").description().contains("else"), true)
}
