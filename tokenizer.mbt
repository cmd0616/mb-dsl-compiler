// 词法分析器：把源码字符串切分为 Token 序列

fn is_digit(c : Char) -> Bool {
  c >= '0' && c <= '9'
}

fn is_alpha(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
}

fn is_space(c : Char) -> Bool {
  c == ' ' || c == '\t' || c == '\n' || c == '\r'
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
      while j < n && is_alpha(chars[j]) {
        j += 1
      }
      let text = String::from_array(chars[i:j])
      let kind = match text {
        "let" => KwLet
        "if" => KwIf
        "then" => KwThen
        "else" => KwElse
        _ => Ident
      }
      result.push(Token::at(kind, text, i))
      i = j
    } else {
      let kind = match c {
        '+' => Plus
        '-' => Minus
        '*' => Star
        '/' => Slash
        '(' => LParen
        ')' => RParen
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
