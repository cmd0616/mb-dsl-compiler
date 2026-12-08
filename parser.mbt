// 递归下降解析器：Token 序列 -> 语句数组

priv struct Parser {
  tokens : Array[Token]
  mut pos : Int
}

fn Parser::new(tokens : Array[Token]) -> Parser {
  { tokens: tokens, pos: 0 }
}

fn Parser::peek(self : Parser) -> Token {
  self.tokens[self.pos]
}

fn Parser::advance(self : Parser) -> Token {
  let t = self.tokens[self.pos]
  self.pos += 1
  t
}

fn Parser::check(self : Parser, kind : TokenKind) -> Bool {
  self.peek().kind == kind
}

fn Parser::eat(self : Parser, kind : TokenKind) -> Bool {
  if self.check(kind) {
    let _ = self.advance()
    true
  } else {
    false
  }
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
  let t = p.advance()
  match t.kind {
    Number => Expr::num(to_int(t.text))
    Ident => Expr::variable(t.text)
    LParen => {
      let e = parse_expr(p)
      let _ = p.eat(RParen)
      e
    }
    KwIf => {
      let cond = parse_expr(p)
      let _ = p.eat(KwThen)
      let then_e = parse_expr(p)
      let _ = p.eat(KwElse)
      let else_e = parse_expr(p)
      If(cond, then_e, else_e)
    }
    _ => Expr::num(0)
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
    let name = p.advance().text
    let _ = p.eat(Assign)
    let value = parse_expr(p)
    Stmt::let_(name, value)
  } else {
    ExprStmt(parse_expr(p))
  }
}

/// 解析 token 序列为语句数组。
pub fn parse_tokens(tokens : Array[Token]) -> Array[Stmt] {
  if tokens.length() == 0 {
    return []
  }
  let p = Parser::new(tokens)
  let stmts : Array[Stmt] = []
  while !p.check(Eof) {
    stmts.push(parse_stmt(p))
    let _ = p.eat(Semicolon)
  }
  stmts
}

/// 解析源码字符串为语句数组。
pub fn parse(src : String) -> Array[Stmt] {
  parse_tokens(tokenize(src))
}
