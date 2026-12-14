// 词法单元定义：TokenKind 枚举 + Token 结构

/// Token 类型。
#derive(Eq)
pub enum TokenKind {
  Number
  Ident
  Plus
  Minus
  Star
  Slash
  LParen
  RParen
  Assign
  Semicolon
  Greater
  Less
  KwLet
  KwIf
  KwThen
  KwElse
  KwFn
  KwModule
  KwImport
  KwPub
  KwStruct
  KwTrue
  KwFalse
  Comma
  LBracket
  RBracket
  LBrace
  RBrace
  Dot
  Colon
  Arrow
  Str
  Eof
}

/// 构造 Number 类型。
pub fn TokenKind::number() -> TokenKind {
  Number
}

/// 构造 Ident 类型。
pub fn TokenKind::ident() -> TokenKind {
  Ident
}

/// 构造字符串字面量类型。
pub fn TokenKind::string_lit() -> TokenKind {
  Str
}

/// 构造数组起始括号类型。
pub fn TokenKind::array_start() -> TokenKind {
  LBracket
}

/// 构造数组结束括号类型。
pub fn TokenKind::array_end() -> TokenKind {
  RBracket
}

/// 构造冒号类型。
pub fn TokenKind::colon() -> TokenKind {
  Colon
}

/// 构造箭头类型。
pub fn TokenKind::arrow() -> TokenKind {
  Arrow
}

/// 构造点号类型。
pub fn TokenKind::dot() -> TokenKind {
  Dot
}

/// 构造左花括号类型。
pub fn TokenKind::lbrace() -> TokenKind {
  LBrace
}

/// 构造右花括号类型。
pub fn TokenKind::rbrace() -> TokenKind {
  RBrace
}

/// 构造 Eof 类型。
pub fn TokenKind::eof() -> TokenKind {
  Eof
}

/// 单个词法单元：类型、原始文本与源码字符偏移。
#derive(Eq)
pub struct Token {
  kind : TokenKind
  text : String
  position : Int
}

/// 创建 Token，默认位置为 0。
pub fn Token::new(kind : TokenKind, text : String) -> Token {
  Token::at(kind, text, 0)
}

/// 创建带源码位置的 Token。
pub fn Token::at(kind : TokenKind, text : String, position : Int) -> Token {
  { kind: kind, text: text, position: position }
}
