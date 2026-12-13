// 递归下降解析器：Token 序列 -> 语句数组
// 第二阶段：稳定诊断码 + 同步恢复，避免静默吞 token 或无限循环。

priv struct Parser {
  tokens : Array[Token]
  mut pos : Int
  diagnostics : DiagnosticBag
  eof_position : Int
}

/// 解析结果：语句与解析阶段诊断。
pub struct ParseResult {
  stmts : Array[Stmt]
  diagnostics : DiagnosticBag
}

/// 创建解析结果。
pub fn ParseResult::new(stmts : Array[Stmt], diagnostics : DiagnosticBag) -> ParseResult {
  { stmts: stmts, diagnostics: diagnostics }
}

/// 解析语句数量。
pub fn ParseResult::len(self : ParseResult) -> Int {
  self.stmts.length()
}

/// 是否解析成功。
pub fn ParseResult::success(self : ParseResult) -> Bool {
  !self.diagnostics.has_errors()
}

fn Parser::new(tokens : Array[Token]) -> Parser {
  let eof_position = if tokens.length() > 0 {
    tokens[tokens.length() - 1].position
  } else {
    0
  }
  { tokens: tokens, pos: 0, diagnostics: DiagnosticBag::new(), eof_position: eof_position }
}

fn Parser::peek(self : Parser) -> Token {
  if self.pos < self.tokens.length() {
    self.tokens[self.pos]
  } else {
    Token::at(Eof, "", self.eof_position)
  }
}

fn Parser::advance(self : Parser) -> Token {
  let token = self.peek()
  if self.pos < self.tokens.length() {
    self.pos += 1
  }
  token
}

fn Parser::check(self : Parser, kind : TokenKind) -> Bool {
  self.peek().kind == kind
}

fn Parser::at_end(self : Parser) -> Bool {
  let token = self.peek()
  token.kind == Eof && token.text == ""
}

fn Parser::current_position(self : Parser) -> Int {
  self.peek().position
}

fn Parser::add_error(self : Parser, code : String, message : String, position : Int) -> Unit {
  self.diagnostics.error(code, message, position)
}

fn Parser::eat(self : Parser, kind : TokenKind) -> Bool {
  if self.check(kind) {
    let _ = self.advance()
    true
  } else {
    false
  }
}

fn Parser::expect(self : Parser, kind : TokenKind, code : String, message : String) -> Bool {
  if self.check(kind) {
    let _ = self.advance()
    true
  } else {
    self.add_error(code, message, self.current_position())
    false
  }
}

fn Parser::can_start_stmt(self : Parser) -> Bool {
  let kind = self.peek().kind
  kind == Number || kind == Ident || kind == KwLet || kind == KwIf || kind == LParen
}

fn Parser::sync(self : Parser) -> Unit {
  while !self.at_end() && !self.can_start_stmt() && !self.check(Semicolon) {
    let _ = self.advance()
  }
  let _ = self.eat(Semicolon)
}

fn to_int(s : String) -> Int {
  let chars = s.to_array()
  let mut result = 0
  for c in chars {
    result = result * 10 + (c.to_int() - 48)
  }
  result
}

fn parse_primary(p : Parser) -> Expr {
  if p.at_end() {
    p.add_error("E010", "expected expression", p.current_position())
    Expr::num(0)
  } else {
    let t = p.advance()
    match t.kind {
      Number => Expr::num(to_int(t.text))
      Ident => Expr::variable(t.text)
      LParen => {
        let e = parse_expr(p)
        if p.check(RParen) {
          let _ = p.advance()
        } else {
          p.add_error("E003", "unclosed parenthesis", p.current_position())
        }
        e
      }
      KwIf => {
        let cond = parse_expr(p)
        let _ = p.expect(KwThen, "E015", "expected 'then'")
        let then_e = parse_expr(p)
        let _ = p.expect(KwElse, "E016", "expected 'else'")
        let else_e = parse_expr(p)
        If(cond, then_e, else_e)
      }
      Eof => {
        p.add_error("E002", "unknown character: " + t.text, t.position)
        Expr::num(0)
      }
      RParen => {
        p.add_error("E003", "unmatched parenthesis", t.position)
        Expr::num(0)
      }
      _ => {
        p.add_error("E012", "unexpected token: " + t.text, t.position)
        Expr::num(0)
      }
    }
  }
}

fn parse_term(p : Parser) -> Expr {
  let mut left = parse_primary(p)
  while p.check(Star) || p.check(Slash) {
    let op = p.advance().text
    let right = parse_primary(p)
    left = Expr::binary(op, left, right)
  }
  left
}

fn parse_add(p : Parser) -> Expr {
  let mut left = parse_term(p)
  while p.check(Plus) || p.check(Minus) {
    let op = p.advance().text
    let right = parse_term(p)
    left = Expr::binary(op, left, right)
  }
  left
}

fn parse_expr(p : Parser) -> Expr {
  let mut left = parse_add(p)
  while p.check(Greater) || p.check(Less) {
    let op = p.advance().text
    let right = parse_add(p)
    left = Compare(op, left, right)
  }
  left
}

fn parse_stmt(p : Parser) -> Stmt {
  if p.eat(KwLet) {
    let mut name = ""
    if p.check(Ident) {
      name = p.advance().text
    } else {
      p.add_error("E013", "expected identifier after 'let'", p.current_position())
      if !p.at_end() {
        let _ = p.advance()
      }
    }
    let _ = p.expect(Assign, "E014", "expected '=' after variable name")
    let value = parse_expr(p)
    Stmt::let_(name, value)
  } else {
    ExprStmt(parse_expr(p))
  }
}

/// 解析 token 序列，返回语句与解析诊断。
pub fn parse_tokens_with_diagnostics(tokens : Array[Token]) -> ParseResult {
  if tokens.length() == 0 {
    return ParseResult::new([], DiagnosticBag::new())
  }
  let p = Parser::new(tokens)
  let stmts : Array[Stmt] = []
  while !p.at_end() {
    if p.peek().kind == Eof && p.peek().text != "" {
      let bad = p.advance()
      p.add_error("E002", "unknown character: " + bad.text, bad.position)
      continue
    }
    let before = p.pos
    stmts.push(parse_stmt(p))
    if p.pos == before {
      let _ = p.advance()
    }
    if !p.at_end() {
      if p.check(Semicolon) {
        let _ = p.advance()
      } else if p.peek().kind == Eof && p.peek().text != "" {
        let bad = p.advance()
        p.add_error("E002", "unknown character: " + bad.text, bad.position)
      } else {
        p.add_error("E011", "expected ';' between statements", p.current_position())
        p.sync()
      }
    }
  }
  ParseResult::new(stmts, p.diagnostics)
}

/// 解析 token 序列为语句数组（兼容旧 API）。
pub fn parse_tokens(tokens : Array[Token]) -> Array[Stmt] {
  parse_tokens_with_diagnostics(tokens).stmts
}

/// 解析源码字符串，返回语句与解析诊断。
pub fn parse_with_diagnostics(src : String) -> ParseResult {
  parse_tokens_with_diagnostics(tokenize(src))
}

/// 解析源码字符串为语句数组（兼容旧 API）。
pub fn parse(src : String) -> Array[Stmt] {
  parse_tokens(tokenize(src))
}
