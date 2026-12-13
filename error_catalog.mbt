// 稳定错误码目录：诊断码对外公开，避免调用方依赖不稳定的消息文本。

/// 编译器诊断码。
#derive(Eq)
pub enum DiagnosticCode {
  EmptySource
  UndefinedVariable
  UnknownCharacter
  UnmatchedParenthesis
  ZeroLiteral
  DivisionOperation
  Internal
}

/// 空源码。
pub fn DiagnosticCode::empty_source() -> DiagnosticCode {
  EmptySource
}

/// 未定义变量。
pub fn DiagnosticCode::undefined_variable() -> DiagnosticCode {
  UndefinedVariable
}

/// 未知字符。
pub fn DiagnosticCode::unknown_character() -> DiagnosticCode {
  UnknownCharacter
}

/// 括号不匹配。
pub fn DiagnosticCode::unmatched_parenthesis() -> DiagnosticCode {
  UnmatchedParenthesis
}

/// 零字面量提示。
pub fn DiagnosticCode::zero_literal() -> DiagnosticCode {
  ZeroLiteral
}

/// 除法提示。
pub fn DiagnosticCode::division_operation() -> DiagnosticCode {
  DivisionOperation
}

/// 内部或未分类诊断。
pub fn DiagnosticCode::internal() -> DiagnosticCode {
  Internal
}

/// 诊断码文本。
pub fn DiagnosticCode::text(self : DiagnosticCode) -> String {
  match self {
    EmptySource => "E000"
    UndefinedVariable => "E001"
    UnknownCharacter => "E002"
    UnmatchedParenthesis => "E003"
    ZeroLiteral => "W001"
    DivisionOperation => "I001"
    Internal => "E999"
  }
}

/// 诊断码默认级别。
pub fn DiagnosticCode::severity(self : DiagnosticCode) -> Severity {
  match self {
    ZeroLiteral => Warning
    DivisionOperation => Info
    Internal => Error
    _ => Error
  }
}

/// 诊断码说明。
pub fn DiagnosticCode::description(self : DiagnosticCode) -> String {
  match self {
    EmptySource => "source contains no meaningful token"
    UndefinedVariable => "variable is used before definition"
    UnknownCharacter => "character is not supported by the language"
    UnmatchedParenthesis => "parenthesis is unmatched"
    ZeroLiteral => "zero literal may be intentional"
    DivisionOperation => "division operation is used"
    Internal => "unclassified diagnostic"
  }
}

/// 根据文本查找诊断码。
pub fn DiagnosticCode::from_text(text : String) -> DiagnosticCode {
  match text {
    "E000" => EmptySource
    "E001" => UndefinedVariable
    "E002" => UnknownCharacter
    "E003" => UnmatchedParenthesis
    "W001" => ZeroLiteral
    "I001" => DivisionOperation
    _ => Internal
  }
}

/// 查找诊断码。
pub fn lookup_diagnostic_code(text : String) -> DiagnosticCode {
  DiagnosticCode::from_text(text)
}

/// 渲染错误码目录。
pub fn render_diagnostic_catalog() -> String {
  "E000  EMPTY_SOURCE         source contains no meaningful token\n" +
  "E001  UNDEFINED_VARIABLE   variable is used before definition\n" +
  "E002  UNKNOWN_CHARACTER    character is not supported by the language\n" +
  "E003  UNMATCHED_PARENTHESIS parenthesis is unmatched\n" +
  "W001  ZERO_LITERAL         zero literal may be intentional\n" +
  "I001  DIVISION_OPERATION   division operation is used\n" +
  "E999  INTERNAL             unclassified diagnostic\n"
}
