// 递归下降解析器：Token 序列 -> 语句数组
// 支持算术、比较、if、let、Bool/String/Array 字面量、类型注解、函数调用与函数定义。

priv struct Parser {
  tokens : Array[Token]
  mut pos : Int
  diagnostics : DiagnosticBag
  eof_position : Int
  mut module_name : String
  imports : Array[String]
  exports : Array[String]
  known_types : Map[String, Bool]
  mut type_params : Array[String]
}

/// 解析结果：语句与解析阶段诊断。
pub struct ParseResult {
  stmts : Array[Stmt]
  diagnostics : DiagnosticBag
}

/// 程序解析结果：完整 Program 与解析阶段诊断。
pub struct ProgramResult {
  program : Program
  diagnostics : DiagnosticBag
}

/// 创建程序解析结果。
pub fn ProgramResult::new(program : Program, diagnostics : DiagnosticBag) -> ProgramResult {
  { program: program, diagnostics: diagnostics }
}

/// 创建解析结果。
pub fn ParseResult::new(stmts : Array[Stmt], diagnostics : DiagnosticBag) -> ParseResult {
  { stmts: stmts, diagnostics: diagnostics }
}

/// 从程序解析结果转换为语句解析结果（兼容旧 API）。
pub fn ParseResult::from_program(result : ProgramResult) -> ParseResult {
  ParseResult::new(result.program.stmts, result.diagnostics)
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
  let known : Map[String, Bool] = Map([])
  let mut i = 0
  while i + 1 < tokens.length() {
    if tokens[i].kind == KwStruct && tokens[i + 1].kind == Ident {
      known[tokens[i + 1].text] = true
      i += 2
    } else {
      i += 1
    }
  }
  {
    tokens: tokens,
    pos: 0,
    diagnostics: DiagnosticBag::new(),
    eof_position: eof_position,
    module_name: "",
    imports: [],
    exports: [],
    known_types: known,
    type_params: [],
  }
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
  kind == Number || kind == Str || kind == Ident || kind == KwLet || kind == KwIf ||
  kind == KwFn || kind == KwStruct || kind == KwTrue || kind == KwFalse || kind == LParen ||
  kind == LBracket || kind == KwModule || kind == KwImport || kind == KwPub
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

fn base_type_from_text(text : String) -> TypeAnn {
  match text {
    "Int" => TypeAnn::int_type()
    "Bool" => TypeAnn::bool_type()
    "String" => TypeAnn::string_type()
    "Array" => TypeAnn::array_type()
    _ => TypeAnn::unknown()
  }
}

fn is_type_param(params : Array[String], name : String) -> Bool {
  let mut found = false
  for param in params {
    if param == name {
      found = true
    }
  }
  found
}

fn parse_type_ann(p : Parser) -> TypeAnn {
  let token = p.advance()
  if token.kind == Ident && is_type_param(p.type_params, token.text) {
    return TypeAnn::var_(token.text)
  }
  if token.kind == Ident && p.known_types.get(token.text) == Some(true) {
    return TypeAnn::named(token.text)
  }
  let base = base_type_from_text(token.text)
  if base == TypeAnn::unknown() {
    p.add_error(DiagnosticCode::unknown_type_annotation().text(), "unknown type annotation: " + token.text, token.position)
    return TypeAnn::unknown()
  }
  match base {
    TArray(_) => {
      if p.check(LBracket) {
        let _ = p.advance()
        let element = parse_type_ann(p)
        if p.check(RBracket) {
          let _ = p.advance()
        } else {
          p.add_error(DiagnosticCode::unmatched_bracket().text(), "expected ']' in type annotation", p.current_position())
        }
        TypeAnn::array_of(element)
      } else {
        base
      }
    }
    _ => base
  }
}

fn parse_args(p : Parser) -> Array[Expr] {
  let args : Array[Expr] = []
  let _ = p.advance()
  if p.check(RParen) {
    let _ = p.advance()
    return args
  }
  while !p.at_end() {
    args.push(parse_expr(p))
    if p.check(Comma) {
      let _ = p.advance()
    } else if p.check(RParen) {
      let _ = p.advance()
      break
    } else {
      p.add_error(
        DiagnosticCode::unmatched_parenthesis().text(),
        "expected ')' after call arguments",
        p.current_position(),
      )
      break
    }
  }
  args
}

fn parse_struct_fields(p : Parser) -> Array[(String, Expr)] {
  let fields : Array[(String, Expr)] = []
  let _ = p.advance()
  if p.check(RBrace) {
    let _ = p.advance()
    return fields
  }
  while !p.at_end() {
    if !p.check(Ident) {
      p.add_error(DiagnosticCode::expected_identifier().text(), "expected field name", p.current_position())
      break
    }
    let name = p.advance().text
    let _ = p.expect(Colon, DiagnosticCode::expected_assign().text(), "expected ':' after field name")
    let value = parse_expr(p)
    fields.push((name, value))
    if p.check(Comma) {
      let _ = p.advance()
    } else if p.check(RBrace) {
      let _ = p.advance()
      break
    } else {
      p.add_error(DiagnosticCode::struct_syntax().text(), "expected '}' after struct fields", p.current_position())
      break
    }
  }
  fields
}

fn parse_array(p : Parser) -> Expr {
  let items : Array[Expr] = []
  if p.check(RBracket) {
    let _ = p.advance()
    return Expr::array(items)
  }
  while !p.at_end() {
    items.push(parse_expr(p))
    if p.check(Comma) {
      let _ = p.advance()
    } else if p.check(RBracket) {
      let _ = p.advance()
      break
    } else {
      p.add_error(
        DiagnosticCode::unmatched_bracket().text(),
        "expected ']' after array elements",
        p.current_position(),
      )
      break
    }
  }
  Expr::array(items)
}

fn parse_params(p : Parser) -> Array[Param] {
  let params : Array[Param] = []
  let _ = p.advance()
  if p.check(RParen) {
    let _ = p.advance()
    return params
  }
  while !p.at_end() {
    if p.check(Ident) {
      let name = p.advance().text
      let ty = if p.eat(Colon) { parse_type_ann(p) } else { TypeAnn::unknown() }
      params.push(Param::new(name, ty))
    } else {
      p.add_error(DiagnosticCode::expected_identifier().text(), "expected parameter name", p.current_position())
      break
    }
    if p.check(Comma) {
      let _ = p.advance()
    } else if p.check(RParen) {
      let _ = p.advance()
      break
    } else {
      p.add_error(
        DiagnosticCode::unmatched_parenthesis().text(),
        "expected ')' after function parameters",
        p.current_position(),
      )
      break
    }
  }
  params
}

fn parse_primary(p : Parser) -> Expr {
  if p.at_end() {
    p.add_error(DiagnosticCode::expected_expression().text(), "expected expression", p.current_position())
    Expr::num(0)
  } else {
    let t = p.advance()
    match t.kind {
      Number => Expr::num(to_int(t.text))
      Str => Expr::string(t.text)
      KwTrue => Expr::bool(true)
      KwFalse => Expr::bool(false)
      LBracket => parse_array(p)
      Ident => {
        if p.check(LParen) {
          Expr::call(t.text, parse_args(p))
        } else if p.check(LBrace) {
          Expr::struct_lit(t.text, parse_struct_fields(p))
        } else {
          Expr::variable(t.text)
        }
      }
      LParen => {
        let e = parse_expr(p)
        if p.check(RParen) {
          let _ = p.advance()
        } else {
          p.add_error(DiagnosticCode::unmatched_parenthesis().text(), "unclosed parenthesis", p.current_position())
        }
        e
      }
      KwIf => {
        let cond = parse_expr(p)
        let _ = p.expect(KwThen, DiagnosticCode::expected_then().text(), "expected 'then'")
        let then_e = parse_expr(p)
        let _ = p.expect(KwElse, DiagnosticCode::expected_else().text(), "expected 'else'")
        let else_e = parse_expr(p)
        If(cond, then_e, else_e)
      }
      Eof => {
        p.add_error(DiagnosticCode::unknown_character().text(), "unknown character: " + t.text, t.position)
        Expr::num(0)
      }
      RParen => {
        p.add_error(DiagnosticCode::unmatched_parenthesis().text(), "unmatched parenthesis", t.position)
        Expr::num(0)
      }
      RBracket => {
        p.add_error(DiagnosticCode::unmatched_bracket().text(), "unmatched bracket", t.position)
        Expr::num(0)
      }
      _ => {
        p.add_error(DiagnosticCode::unexpected_token().text(), "unexpected token: " + t.text, t.position)
        Expr::num(0)
      }
    }
  }
}

fn parse_postfix(p : Parser) -> Expr {
  let mut expr = parse_primary(p)
  while p.check(Dot) {
    let _ = p.advance()
    if p.check(Ident) {
      let field = p.advance().text
      expr = Expr::field(expr, field)
    } else {
      p.add_error(DiagnosticCode::expected_identifier().text(), "expected field name after '.'", p.current_position())
    }
  }
  expr
}

fn parse_term(p : Parser) -> Expr {
  let mut left = parse_postfix(p)
  while p.check(Star) || p.check(Slash) {
    let op = p.advance().text
    let right = parse_postfix(p)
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

fn parse_module_decl(p : Parser) -> Unit {
  let _ = p.advance()
  if p.check(Ident) {
    p.module_name = p.advance().text
  } else {
    p.add_error(DiagnosticCode::expected_module_name().text(), "expected module name after 'module'", p.current_position())
  }
}

fn parse_import_decl(p : Parser) -> Unit {
  let _ = p.advance()
  if p.check(Ident) {
    p.imports.push(p.advance().text)
  } else {
    p.add_error(DiagnosticCode::expected_import_name().text(), "expected module name after 'import'", p.current_position())
  }
}

fn parse_struct_stmt(p : Parser) -> Stmt {
  let _ = p.advance()
  let mut name = ""
  if p.check(Ident) {
    name = p.advance().text
  } else {
    p.add_error(DiagnosticCode::expected_identifier().text(), "expected struct name", p.current_position())
  }
  if !p.check(LBrace) {
    p.add_error(DiagnosticCode::struct_syntax().text(), "expected '{' after struct name", p.current_position())
    return Stmt::struct_def(name, [])
  }
  let _ = p.advance()
  let fields : Array[Param] = []
  while !p.at_end() && !p.check(RBrace) {
    if !p.check(Ident) {
      p.add_error(DiagnosticCode::expected_identifier().text(), "expected field name", p.current_position())
      break
    }
    let field_name = p.advance().text
    let field_type = if p.eat(Colon) { parse_type_ann(p) } else { TypeAnn::unknown() }
    fields.push(Param::new(field_name, field_type))
    if p.check(Comma) {
      let _ = p.advance()
    } else {
      break
    }
  }
  let _ = p.expect(RBrace, DiagnosticCode::struct_syntax().text(), "expected '}' after struct fields")
  Stmt::struct_def(name, fields)
}

fn parse_type_params(p : Parser) -> Array[String] {
  let result : Array[String] = []
  if p.eat(LBracket) {
    if p.check(Ident) {
      result.push(p.advance().text)
      while p.eat(Comma) {
        if p.check(Ident) {
          result.push(p.advance().text)
        } else {
          p.add_error(DiagnosticCode::generic_syntax().text(), "expected type parameter name", p.current_position())
          break
        }
      }
    } else {
      p.add_error(DiagnosticCode::generic_syntax().text(), "expected type parameter name", p.current_position())
    }
    let _ = p.expect(RBracket, DiagnosticCode::generic_syntax().text(), "expected ']' after type parameters")
  }
  result
}

fn parse_fn_stmt(p : Parser) -> Stmt {
  let _ = p.advance()
  let mut name = ""
  if p.check(Ident) {
    name = p.advance().text
  } else {
    p.add_error(DiagnosticCode::expected_identifier().text(), "expected function name", p.current_position())
  }
  let saved_type_params = p.type_params
  let type_params = parse_type_params(p)
  p.type_params = type_params
  if p.check(LParen) {
    let params = parse_params(p)
    let return_type = if p.eat(Arrow) { parse_type_ann(p) } else { TypeAnn::unknown() }
    let _ = p.expect(Assign, DiagnosticCode::expected_assign().text(), "expected '=' after function signature")
    let body = parse_expr(p)
    p.type_params = saved_type_params
    Stmt::function_generic(name, type_params, params, return_type, body)
  } else {
    p.add_error(
      DiagnosticCode::unexpected_token().text(),
      "expected '(' after function name",
      p.current_position(),
    )
    p.type_params = saved_type_params
    Stmt::function_generic(name, [], [], TypeAnn::unknown(), Expr::num(0))
  }
}

fn is_exportable(stmt : Stmt) -> Bool {
  match stmt {
    FunctionDefinition(_, _, _, _, _) => true
    Let(_, _, _) => true
    StructDefinition(_, _) => true
    ExprStmt(_) => false
  }
}

fn declared_name(stmt : Stmt) -> String {
  match stmt {
    FunctionDefinition(name, _, _, _, _) => name
    Let(name, _, _) => name
    StructDefinition(name, _) => name
    ExprStmt(_) => ""
  }
}

fn parse_stmt(p : Parser) -> Stmt {
  let is_pub = p.eat(KwPub)
  let stmt = if p.check(KwFn) {
    parse_fn_stmt(p)
  } else if p.check(KwStruct) {
    parse_struct_stmt(p)
  } else if p.eat(KwLet) {
    let mut name = ""
    if p.check(Ident) {
      name = p.advance().text
    } else {
      p.add_error(DiagnosticCode::expected_identifier().text(), "expected identifier after 'let'", p.current_position())
      if !p.at_end() {
        let _ = p.advance()
      }
    }
    let ty = if p.eat(Colon) { parse_type_ann(p) } else { TypeAnn::unknown() }
    let _ = p.expect(Assign, DiagnosticCode::expected_assign().text(), "expected '=' after variable name")
    let value = parse_expr(p)
    Stmt::let_typed(name, ty, value)
  } else {
    if is_pub {
      p.add_error(DiagnosticCode::invalid_pub().text(), "'pub' must precede a function or let declaration", p.current_position())
    }
    ExprStmt(parse_expr(p))
  }
  if is_pub && is_exportable(stmt) {
    let _ = p.exports.push(declared_name(stmt))
  }
  stmt
}

/// 解析 token 序列，返回完整 Program 与解析诊断。
pub fn parse_program_tokens_with_diagnostics(tokens : Array[Token]) -> ProgramResult {
  if tokens.length() == 0 {
    let stmts : Array[Stmt] = []
    return ProgramResult::new(Program::new(stmts), DiagnosticBag::new())
  }
  let p = Parser::new(tokens)
  let stmts : Array[Stmt] = []
  while !p.at_end() {
    if p.peek().kind == Eof && p.peek().text != "" {
      let bad = p.advance()
      p.add_error(DiagnosticCode::unknown_character().text(), "unknown character: " + bad.text, bad.position)
      continue
    }
    let before = p.pos
    if p.check(KwModule) {
      parse_module_decl(p)
    } else if p.check(KwImport) {
      parse_import_decl(p)
    } else {
      stmts.push(parse_stmt(p))
    }
    if p.pos == before {
      let _ = p.advance()
    }
    if !p.at_end() {
      if p.check(Semicolon) {
        let _ = p.advance()
      } else if p.peek().kind == Eof && p.peek().text != "" {
        let bad = p.advance()
        p.add_error(DiagnosticCode::unknown_character().text(), "unknown character: " + bad.text, bad.position)
      } else {
        p.add_error(DiagnosticCode::expected_semicolon().text(), "expected ';' between statements", p.current_position())
        p.sync()
      }
    }
  }
  let program = Program::with_module(p.module_name, p.imports, stmts, p.exports)
  ProgramResult::new(program, p.diagnostics)
}

/// 解析 token 序列，返回语句与解析诊断。
pub fn parse_tokens_with_diagnostics(tokens : Array[Token]) -> ParseResult {
  ParseResult::from_program(parse_program_tokens_with_diagnostics(tokens))
}

/// 解析源码字符串，返回完整 Program 与解析诊断。
pub fn parse_program_with_diagnostics(src : String) -> ProgramResult {
  parse_program_tokens_with_diagnostics(tokenize(src))
}

/// 解析源码字符串为完整 Program。
pub fn parse_program(src : String) -> Program {
  parse_program_with_diagnostics(src).program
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
