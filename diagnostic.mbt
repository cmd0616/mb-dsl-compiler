// 诊断系统：结构化的编译错误与警告信息

/// 诊断级别。
#derive(Eq)
pub enum Severity {
  Error
  Warning
  Info
}

/// 构造 Error 级别。
pub fn Severity::error() -> Severity {
  Error
}

/// 构造 Warning 级别。
pub fn Severity::warning() -> Severity {
  Warning
}

/// 构造 Info 级别。
pub fn Severity::info() -> Severity {
  Info
}

/// 级别名称。
pub fn Severity::name(self : Severity) -> String {
  match self {
    Error => "error"
    Warning => "warning"
    Info => "info"
  }
}

/// 单条诊断记录。
#derive(Eq)
pub struct Diagnostic {
  severity : Severity
  code : String
  message : String
  position : Int
  file : String
}

/// 创建诊断记录（无文件来源，兼容单文件场景）。
pub fn Diagnostic::new(severity : Severity, code : String, message : String, position : Int) -> Diagnostic {
  { severity: severity, code: code, message: message, position: position, file: "" }
}

/// 创建带文件来源的诊断记录。
pub fn Diagnostic::at_file(
  severity : Severity,
  code : String,
  message : String,
  position : Int,
  file : String,
) -> Diagnostic {
  { severity: severity, code: code, message: message, position: position, file: file }
}

/// 判断是否错误级别。
pub fn Diagnostic::is_error(self : Diagnostic) -> Bool {
  self.severity == Error
}

/// 格式化为单行文本。
pub fn Diagnostic::format(self : Diagnostic) -> String {
  let at = if self.file.length() > 0 {
    self.file + ":" + self.position.to_string()
  } else {
    "pos " + self.position.to_string()
  }
  self.severity.name() + "[" + self.code + "]: " + self.message + " @ " + at
}

/// 诊断收集器。
pub struct DiagnosticBag {
  items : Array[Diagnostic]
}

/// 创建空收集器。
pub fn DiagnosticBag::new() -> DiagnosticBag {
  { items: [] }
}

/// 添加诊断。
pub fn DiagnosticBag::add(self : DiagnosticBag, item : Diagnostic) -> Unit {
  self.items.push(item)
}

/// 添加错误。
pub fn DiagnosticBag::error(self : DiagnosticBag, code : String, message : String, position : Int) -> Unit {
  self.add(Diagnostic::new(Error, code, message, position))
}

/// 添加带文件来源的错误。
pub fn DiagnosticBag::error_at(
  self : DiagnosticBag,
  code : String,
  message : String,
  position : Int,
  file : String,
) -> Unit {
  self.add(Diagnostic::at_file(Error, code, message, position, file))
}

/// 添加警告。
pub fn DiagnosticBag::warning(self : DiagnosticBag, code : String, message : String, position : Int) -> Unit {
  self.add(Diagnostic::new(Warning, code, message, position))
}

/// 添加信息。
pub fn DiagnosticBag::info(self : DiagnosticBag, code : String, message : String, position : Int) -> Unit {
  self.add(Diagnostic::new(Info, code, message, position))
}

/// 诊断数量。
pub fn DiagnosticBag::len(self : DiagnosticBag) -> Int {
  self.items.length()
}

/// 错误数量。
pub fn DiagnosticBag::error_count(self : DiagnosticBag) -> Int {
  let mut count = 0
  for item in self.items {
    if item.is_error() {
      count += 1
    }
  }
  count
}

/// 是否有错误。
pub fn DiagnosticBag::has_errors(self : DiagnosticBag) -> Bool {
  self.error_count() > 0
}

/// 获取第 index 条诊断。
pub fn DiagnosticBag::at(self : DiagnosticBag, index : Int) -> Diagnostic {
  if index >= 0 && index < self.items.length() {
    self.items[index]
  } else {
    Diagnostic::new(Info, "OUT_OF_RANGE", "index out of range", -1)
  }
}

/// 判断是否已有相同诊断。
pub fn DiagnosticBag::contains(self : DiagnosticBag, item : Diagnostic) -> Bool {
  for existing in self.items {
    if existing == item {
      return true
    }
  }
  false
}

/// 合并另一个诊断包，跳过完全相同的诊断。
pub fn DiagnosticBag::merge(self : DiagnosticBag, other : DiagnosticBag) -> Unit {
  for item in other.items {
    if !self.contains(item) {
      self.items.push(item)
    }
  }
}

/// 只合并非错误诊断。
pub fn DiagnosticBag::merge_non_errors(self : DiagnosticBag, other : DiagnosticBag) -> Unit {
  for item in other.items {
    if !item.is_error() && !self.contains(item) {
      self.items.push(item)
    }
  }
}

/// 格式化所有诊断。
pub fn DiagnosticBag::format_all(self : DiagnosticBag) -> String {
  let mut out = ""
  for item in self.items {
    out = out + item.format() + "\n"
  }
  out
}

fn has_prefix(text : String, prefix : String) -> Bool {
  if text.length() < prefix.length() {
    return false
  }
  let mut i = 0
  while i < prefix.length() {
    if text[i] != prefix[i] {
      return false
    }
    i += 1
  }
  true
}

/// 从 CheckReport 的错误信息构建诊断包，并保留检查级别。
pub fn from_report(report : CheckReport) -> DiagnosticBag {
  let bag = DiagnosticBag::new()
  let mut i = 0
  while i < report.errors.length() {
    let message = report.errors[i]
    if has_prefix(message, "warning:") {
      bag.warning(DiagnosticCode::zero_literal().text(), message, i)
    } else if has_prefix(message, "note:") {
      bag.info(DiagnosticCode::division_operation().text(), message, i)
    } else {
      bag.error(DiagnosticCode::undefined_variable().text(), message, i)
    }
    i += 1
  }
  bag
}
