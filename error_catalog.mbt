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
  ExpectedExpression
  ExpectedSemicolon
  UnexpectedToken
  ExpectedIdentifier
  ExpectedAssign
  ExpectedThen
  ExpectedElse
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

/// 期望表达式。
pub fn DiagnosticCode::expected_expression() -> DiagnosticCode {
  ExpectedExpression
}

/// 期望分号。
pub fn DiagnosticCode::expected_semicolon() -> DiagnosticCode {
  ExpectedSemicolon
}

/// 非预期 token。
pub fn DiagnosticCode::unexpected_token() -> DiagnosticCode {
  UnexpectedToken
}

/// 期望标识符。
pub fn DiagnosticCode::expected_identifier() -> DiagnosticCode {
  ExpectedIdentifier
}

/// 期望赋值号。
pub fn DiagnosticCode::expected_assign() -> DiagnosticCode {
  ExpectedAssign
}

/// 期望 then。
pub fn DiagnosticCode::expected_then() -> DiagnosticCode {
  ExpectedThen
}

/// 期望 else。
pub fn DiagnosticCode::expected_else() -> DiagnosticCode {
  ExpectedElse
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
    ExpectedExpression => "E010"
    ExpectedSemicolon => "E011"
    UnexpectedToken => "E012"
    ExpectedIdentifier => "E013"
    ExpectedAssign => "E014"
    ExpectedThen => "E015"
    ExpectedElse => "E016"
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
    ExpectedExpression => "expected an expression"
    ExpectedSemicolon => "expected ';' between statements"
    UnexpectedToken => "unexpected token"
    ExpectedIdentifier => "expected identifier after 'let'"
    ExpectedAssign => "expected '=' after variable name"
    ExpectedThen => "expected 'then' in if expression"
    ExpectedElse => "expected 'else' in if expression"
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
    "E010" => ExpectedExpression
    "E011" => ExpectedSemicolon
    "E012" => UnexpectedToken
    "E013" => ExpectedIdentifier
    "E014" => ExpectedAssign
    "E015" => ExpectedThen
    "E016" => ExpectedElse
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
  "E010  EXPECTED_EXPRESSION  expected an expression\n" +
  "E011  EXPECTED_SEMICOLON  expected ';' between statements\n" +
  "E012  UNEXPECTED_TOKEN     unexpected token\n" +
  "E013  EXPECTED_IDENTIFIER  expected identifier after 'let'\n" +
  "E014  EXPECTED_ASSIGN      expected '=' after variable name\n" +
  "E015  EXPECTED_THEN        expected 'then' in if expression\n" +
  "E016  EXPECTED_ELSE        expected 'else' in if expression\n" +
  "E999  INTERNAL             unclassified diagnostic\n"
}
