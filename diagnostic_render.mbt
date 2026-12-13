// 源码级诊断渲染：把字符位置转换为行列，并输出带上下文的诊断文本。

/// 源码位置（1-based 行号与列号）。
#derive(Eq)
pub struct SourceLocation {
  line : Int
  column : Int
}

/// 创建源码位置。
pub fn SourceLocation::new(line : Int, column : Int) -> SourceLocation {
  { line: line, column: column }
}

/// 位置文本。
pub fn SourceLocation::to_text(self : SourceLocation) -> String {
  self.line.to_string() + ":" + self.column.to_string()
}

/// 计算字符位置对应的行列。
pub fn location_at(source : String, position : Int) -> SourceLocation {
  let chars = source.to_array()
  let mut line = 1
  let mut column = 1
  let mut i = 0
  while i < chars.length() && i < position {
    if chars[i] == '\n' {
      line += 1
      column = 1
    } else {
      column += 1
    }
    i += 1
  }
  SourceLocation::new(line, column)
}

/// 取指定行文本。
pub fn source_line(source : String, target_line : Int) -> String {
  let chars = source.to_array()
  let mut current = 1
  let mut start = 0
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '\n' {
      if current == target_line {
        return String::from_array(chars[start:i])
      }
      current += 1
      start = i + 1
    }
    i += 1
  }
  if current == target_line {
    String::from_array(chars[start:chars.length()])
  } else {
    ""
  }
}

/// 生成指定数量的空格。
pub fn spaces(count : Int) -> String {
  let mut text = ""
  let mut i = 0
  while i < count {
    text = text + " "
    i += 1
  }
  text
}

/// 渲染单条诊断，带行列与源码行。
pub fn render_diagnostic(diagnostic : Diagnostic, source : String) -> String {
  let location = location_at(source, diagnostic.position)
  let line_text = source_line(source, location.line)
  DiagnosticCode::from_text(diagnostic.code).text() + " " +
  diagnostic.severity.name() + ": " + diagnostic.message + "\n" +
  "  --> " + location.to_text() + "\n" +
  "   |\n" +
  " " + location.line.to_string() + " | " + line_text + "\n" +
  "   | " + spaces(location.column - 1) + "^\n"
}

/// 渲染诊断包，带源码上下文。
pub fn render_diagnostics(bag : DiagnosticBag, source : String) -> String {
  let mut out = ""
  for item in bag.items {
    out = out + render_diagnostic(item, source)
  }
  out
}

/// 渲染简洁诊断，不带源码行。
pub fn render_compact_diagnostics(bag : DiagnosticBag, source : String) -> String {
  let mut out = ""
  for item in bag.items {
    let location = location_at(source, item.position)
    out = out + item.severity.name() + "[" + item.code + "]: " + item.message +
      " @" + location.to_text() + "\n"
  }
  out
}
