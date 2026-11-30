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

/// 构造 Eof 类型。
pub fn TokenKind::eof() -> TokenKind {
  Eof
}

/// 单个词法单元：类型 + 原始文本。
#derive(Eq)
pub struct Token {
  kind : TokenKind
  text : String
}

/// 创建 Token。
pub fn Token::new(kind : TokenKind, text : String) -> Token {
  { kind: kind, text: text }
}
