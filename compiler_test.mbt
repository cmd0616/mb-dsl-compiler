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
