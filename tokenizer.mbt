// 词法分析器：把源码字符串切分为 Token 序列

fn is_digit(c : Char) -> Bool {
  c >= '0' && c <= '9'
}

fn is_alpha(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_'
}

fn is_space(c : Char) -> Bool {
  c == ' ' || c == '\t' || c == '\n' || c == '\r'
}

fn keyword(text : String) -> TokenKind {
  match text {
    "let" => KwLet
    "if" => KwIf
    "then" => KwThen
    "else" => KwElse
    "fn" => KwFn
    "module" => KwModule
    "import" => KwImport
    "pub" => KwPub
    "struct" => KwStruct
    "true" => KwTrue
    "false" => KwFalse
    _ => Ident
  }
}

/// 扫描字符串字面量，返回解码后的内容。
fn scan_string(chars : Array[Char], start : Int) -> (String, Int) {
  let buf : Array[Char] = []
  let n = chars.length()
  let mut i = start + 1
  while i < n && chars[i] != '"' {
    if chars[i] == '\\' && i + 1 < n {
      let escaped = chars[i + 1]
      if escaped == 'n' {
        buf.push('\n')
      } else if escaped == 't' {
        buf.push('\t')
      } else if escaped == '"' {
        buf.push('"')
      } else if escaped == '\\' {
        buf.push('\\')
      } else {
        buf.push(escaped)
      }
      i += 2
    } else {
      buf.push(chars[i])
      i += 1
    }
  }
  if i < n {
    i += 1
  }
  (String::from_array(buf), i)
}

/// 将源码切分为 Token 数组（末尾附加 Eof）。
pub fn tokenize(src : String) -> Array[Token] {
  let result : Array[Token] = []
  let chars = src.to_array()
  let n = chars.length()
  let mut i = 0
  while i < n {
    let c = chars[i]
    if is_space(c) {
      i += 1
    } else if is_digit(c) {
      let mut j = i
      while j < n && is_digit(chars[j]) {
        j += 1
      }
      let text = String::from_array(chars[i:j])
      result.push(Token::at(Number, text, i))
      i = j
    } else if is_alpha(c) {
      let mut j = i
      while j < n && (is_alpha(chars[j]) || is_digit(chars[j])) {
        j += 1
      }
      let text = String::from_array(chars[i:j])
      result.push(Token::at(keyword(text), text, i))
      i = j
    } else if c == '"' {
      let (text, next) = scan_string(chars, i)
      result.push(Token::at(Str, text, i))
      i = next
    } else if c == '-' && i + 1 < n && chars[i + 1] == '>' {
      result.push(Token::at(Arrow, "->", i))
      i += 2
    } else {
      let kind = match c {
        '+' => Plus
        '-' => Minus
        '*' => Star
        '/' => Slash
        '(' => LParen
        ')' => RParen
        ',' => Comma
        '[' => LBracket
        ']' => RBracket
        '{' => LBrace
        '}' => RBrace
        '.' => Dot
        ':' => Colon
        '=' => Assign
        ';' => Semicolon
        '>' => Greater
        '<' => Less
        _ => Eof
      }
      result.push(Token::at(kind, c.to_string(), i))
      i += 1
    }
  }
  result.push(Token::at(Eof, "", n))
  result
}
