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
  TypeMismatchLhs
  TypeMismatchRhs
  DivisionByZero
  InvalidCondition
  BranchTypeMismatch
  UnknownOperator
  UnknownFunction
  CallArityMismatch
  CallDepthExceeded
  UnknownTypeAnnotation
  AnnotationMismatch
  ArrayElementMismatch
  UnmatchedBracket
  ReturnAnnotationMismatch
  InvalidPub
  ExpectedModuleName
  ExpectedImportName
  DuplicateModule
  UnknownImport
  CircularImport
  EntryNotFound
  StructSyntax
  UnknownStruct
  UnknownField
  InvalidFieldAccess
  GenericSyntax
  InvisibleName
  DuplicateSymbol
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

/// 左操作数类型不匹配。
pub fn DiagnosticCode::type_mismatch_lhs() -> DiagnosticCode {
  TypeMismatchLhs
}

/// 右操作数类型不匹配。
pub fn DiagnosticCode::type_mismatch_rhs() -> DiagnosticCode {
  TypeMismatchRhs
}

/// 除零。
pub fn DiagnosticCode::division_by_zero() -> DiagnosticCode {
  DivisionByZero
}

/// 条件类型错误。
pub fn DiagnosticCode::invalid_condition() -> DiagnosticCode {
  InvalidCondition
}

/// 分支类型不一致。
pub fn DiagnosticCode::branch_type_mismatch() -> DiagnosticCode {
  BranchTypeMismatch
}

/// 未知运算符。
pub fn DiagnosticCode::unknown_operator() -> DiagnosticCode {
  UnknownOperator
}

/// 未知函数。
pub fn DiagnosticCode::unknown_function() -> DiagnosticCode {
  UnknownFunction
}

/// 调用参数数量错误。
pub fn DiagnosticCode::call_arity_mismatch() -> DiagnosticCode {
  CallArityMismatch
}

/// 调用深度超出限制。
pub fn DiagnosticCode::call_depth_exceeded() -> DiagnosticCode {
  CallDepthExceeded
}

/// 未知类型注解。
pub fn DiagnosticCode::unknown_type_annotation() -> DiagnosticCode {
  UnknownTypeAnnotation
}

/// 注解与实际类型不匹配。
pub fn DiagnosticCode::annotation_mismatch() -> DiagnosticCode {
  AnnotationMismatch
}

/// 数组元素类型不一致。
pub fn DiagnosticCode::array_element_mismatch() -> DiagnosticCode {
  ArrayElementMismatch
}

/// 数组括号不匹配。
pub fn DiagnosticCode::unmatched_bracket() -> DiagnosticCode {
  UnmatchedBracket
}

/// 函数返回类型注解不匹配。
pub fn DiagnosticCode::return_annotation_mismatch() -> DiagnosticCode {
  ReturnAnnotationMismatch
}

/// pub 修饰位置无效。
pub fn DiagnosticCode::invalid_pub() -> DiagnosticCode {
  InvalidPub
}

/// 缺少模块名。
pub fn DiagnosticCode::expected_module_name() -> DiagnosticCode {
  ExpectedModuleName
}

/// 缺少导入模块名。
pub fn DiagnosticCode::expected_import_name() -> DiagnosticCode {
  ExpectedImportName
}

/// 模块名重复。
pub fn DiagnosticCode::duplicate_module() -> DiagnosticCode {
  DuplicateModule
}

/// 导入的模块不存在。
pub fn DiagnosticCode::unknown_import() -> DiagnosticCode {
  UnknownImport
}

/// 模块依赖成环。
pub fn DiagnosticCode::circular_import() -> DiagnosticCode {
  CircularImport
}

/// 入口模块不存在。
pub fn DiagnosticCode::entry_not_found() -> DiagnosticCode {
  EntryNotFound
}

/// struct 语法错误。
pub fn DiagnosticCode::struct_syntax() -> DiagnosticCode {
  StructSyntax
}

/// 未知结构体类型。
pub fn DiagnosticCode::unknown_struct() -> DiagnosticCode {
  UnknownStruct
}

/// 未知字段。
pub fn DiagnosticCode::unknown_field() -> DiagnosticCode {
  UnknownField
}

/// 字段访问对象不是结构体。
pub fn DiagnosticCode::invalid_field_access() -> DiagnosticCode {
  InvalidFieldAccess
}

/// 泛型函数类型参数语法错误。
pub fn DiagnosticCode::generic_syntax() -> DiagnosticCode {
  GenericSyntax
}

/// 跨模块引用不可见。
pub fn DiagnosticCode::invisible_name() -> DiagnosticCode {
  InvisibleName
}

/// 符号在多个模块中重复定义。
pub fn DiagnosticCode::duplicate_symbol() -> DiagnosticCode {
  DuplicateSymbol
}

/// 内部或未分类诊断。
pub fn DiagnosticCode::internal() -> DiagnosticCode {
  Internal
}

/// 所有已注册诊断码，便于目录校验与穷举测试。
pub fn DiagnosticCode::all() -> Array[DiagnosticCode] {
  [
    EmptySource, UndefinedVariable, UnknownCharacter, UnmatchedParenthesis,
    ZeroLiteral, DivisionOperation, ExpectedExpression, ExpectedSemicolon,
    UnexpectedToken, ExpectedIdentifier, ExpectedAssign, ExpectedThen, ExpectedElse,
    TypeMismatchLhs, TypeMismatchRhs, DivisionByZero, InvalidCondition,
    BranchTypeMismatch, UnknownOperator, UnknownFunction, CallArityMismatch,
    CallDepthExceeded, UnknownTypeAnnotation, AnnotationMismatch, ArrayElementMismatch,
    UnmatchedBracket, ReturnAnnotationMismatch, InvalidPub, ExpectedModuleName,
    ExpectedImportName, DuplicateModule, UnknownImport, CircularImport, EntryNotFound,
    StructSyntax, UnknownStruct, UnknownField, InvalidFieldAccess, GenericSyntax,
    InvisibleName, DuplicateSymbol, Internal,
  ]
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
    TypeMismatchLhs => "E101"
    TypeMismatchRhs => "E102"
    DivisionByZero => "E103"
    InvalidCondition => "E104"
    BranchTypeMismatch => "E105"
    UnknownOperator => "E106"
    UnknownFunction => "E017"
    CallArityMismatch => "E018"
    CallDepthExceeded => "E019"
    UnknownTypeAnnotation => "E020"
    AnnotationMismatch => "E021"
    ArrayElementMismatch => "E022"
    UnmatchedBracket => "E023"
    ReturnAnnotationMismatch => "E024"
    InvalidPub => "E025"
    ExpectedModuleName => "E026"
    ExpectedImportName => "E027"
    DuplicateModule => "E030"
    UnknownImport => "E031"
    CircularImport => "E032"
    EntryNotFound => "E033"
    StructSyntax => "E034"
    UnknownStruct => "E035"
    UnknownField => "E036"
    InvalidFieldAccess => "E037"
    GenericSyntax => "E038"
    InvisibleName => "E039"
    DuplicateSymbol => "E040"
    Internal => "E999"
  }
}

/// 诊断码符号名，用于目录渲染。
pub fn DiagnosticCode::code_name(self : DiagnosticCode) -> String {
  match self {
    EmptySource => "EMPTY_SOURCE"
    UndefinedVariable => "UNDEFINED_VARIABLE"
    UnknownCharacter => "UNKNOWN_CHARACTER"
    UnmatchedParenthesis => "UNMATCHED_PARENTHESIS"
    ZeroLiteral => "ZERO_LITERAL"
    DivisionOperation => "DIVISION_OPERATION"
    ExpectedExpression => "EXPECTED_EXPRESSION"
    ExpectedSemicolon => "EXPECTED_SEMICOLON"
    UnexpectedToken => "UNEXPECTED_TOKEN"
    ExpectedIdentifier => "EXPECTED_IDENTIFIER"
    ExpectedAssign => "EXPECTED_ASSIGN"
    ExpectedThen => "EXPECTED_THEN"
    ExpectedElse => "EXPECTED_ELSE"
    TypeMismatchLhs => "TYPE_MISMATCH_LHS"
    TypeMismatchRhs => "TYPE_MISMATCH_RHS"
    DivisionByZero => "DIVISION_BY_ZERO"
    InvalidCondition => "INVALID_CONDITION"
    BranchTypeMismatch => "BRANCH_TYPE_MISMATCH"
    UnknownOperator => "UNKNOWN_OPERATOR"
    UnknownFunction => "UNKNOWN_FUNCTION"
    CallArityMismatch => "CALL_ARITY_MISMATCH"
    CallDepthExceeded => "CALL_DEPTH_EXCEEDED"
    UnknownTypeAnnotation => "UNKNOWN_TYPE_ANNOTATION"
    AnnotationMismatch => "ANNOTATION_MISMATCH"
    ArrayElementMismatch => "ARRAY_ELEMENT_MISMATCH"
    UnmatchedBracket => "UNMATCHED_BRACKET"
    ReturnAnnotationMismatch => "RETURN_ANNOTATION_MISMATCH"
    InvalidPub => "INVALID_PUB"
    ExpectedModuleName => "EXPECTED_MODULE_NAME"
    ExpectedImportName => "EXPECTED_IMPORT_NAME"
    DuplicateModule => "DUPLICATE_MODULE"
    UnknownImport => "UNKNOWN_IMPORT"
    CircularImport => "CIRCULAR_IMPORT"
    EntryNotFound => "ENTRY_NOT_FOUND"
    StructSyntax => "STRUCT_SYNTAX"
    UnknownStruct => "UNKNOWN_STRUCT"
    UnknownField => "UNKNOWN_FIELD"
    InvalidFieldAccess => "INVALID_FIELD_ACCESS"
    GenericSyntax => "GENERIC_SYNTAX"
    InvisibleName => "INVISIBLE_NAME"
    DuplicateSymbol => "DUPLICATE_SYMBOL"
    Internal => "INTERNAL"
  }
}

/// 从诊断消息中提取可快速修复的符号名；未知格式返回空字符串。
pub fn DiagnosticCode::suggested_symbol(self : DiagnosticCode, message : String) -> String {
  if self != UndefinedVariable && self != UnknownFunction {
    return ""
  }
  let prefix = if self == UndefinedVariable {
    "undefined variable: "
  } else {
    "unknown function: "
  }
  if !message.has_prefix(prefix) {
    return ""
  }
  message[prefix.length():].to_owned()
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
    TypeMismatchLhs => "left operand has an incompatible type"
    TypeMismatchRhs => "right operand has an incompatible type"
    DivisionByZero => "division by zero"
    InvalidCondition => "if condition must be Bool"
    BranchTypeMismatch => "if branches must have the same type"
    UnknownOperator => "unknown operator"
    UnknownFunction => "called function is not defined"
    CallArityMismatch => "call argument count does not match function arity"
    CallDepthExceeded => "function call depth exceeded the configured limit"
    UnknownTypeAnnotation => "type annotation is not recognized"
    AnnotationMismatch => "value type does not match the declared annotation"
    ArrayElementMismatch => "array elements must have compatible types"
    UnmatchedBracket => "array bracket is unmatched"
    ReturnAnnotationMismatch => "function body type does not match the declared return type"
    InvalidPub => "'pub' must precede a function or let declaration"
    ExpectedModuleName => "expected module name after 'module'"
    ExpectedImportName => "expected module name after 'import'"
    DuplicateModule => "duplicate module name"
    UnknownImport => "imported module is not found"
    CircularImport => "module dependency contains a cycle"
    EntryNotFound => "entry module is not found"
    StructSyntax => "invalid struct declaration or literal syntax"
    UnknownStruct => "struct type is not declared"
    UnknownField => "field does not exist on the struct type"
    InvalidFieldAccess => "field access requires a struct value"
    GenericSyntax => "invalid generic type parameter syntax"
    InvisibleName => "cross-module reference requires importing the module and a pub declaration"
    DuplicateSymbol => "symbol is defined in more than one reachable module"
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
    "E101" => TypeMismatchLhs
    "E102" => TypeMismatchRhs
    "E103" => DivisionByZero
    "E104" => InvalidCondition
    "E105" => BranchTypeMismatch
    "E106" => UnknownOperator
    "E017" => UnknownFunction
    "E018" => CallArityMismatch
    "E019" => CallDepthExceeded
    "E020" => UnknownTypeAnnotation
    "E021" => AnnotationMismatch
    "E022" => ArrayElementMismatch
    "E023" => UnmatchedBracket
    "E024" => ReturnAnnotationMismatch
    "E025" => InvalidPub
    "E026" => ExpectedModuleName
    "E027" => ExpectedImportName
    "E030" => DuplicateModule
    "E031" => UnknownImport
    "E032" => CircularImport
    "E033" => EntryNotFound
    "E034" => StructSyntax
    "E035" => UnknownStruct
    "E036" => UnknownField
    "E037" => InvalidFieldAccess
    "E038" => GenericSyntax
    "E039" => InvisibleName
    "E040" => DuplicateSymbol
    "E999" => Internal
    _ => Internal
  }
}

/// 查找诊断码。
pub fn lookup_diagnostic_code(text : String) -> DiagnosticCode {
  DiagnosticCode::from_text(text)
}

/// 渲染错误码目录，直接从枚举、文本和说明生成，避免第四份手工目录。
pub fn render_diagnostic_catalog() -> String {
  let mut out = ""
  for code in DiagnosticCode::all() {
    let name = code.code_name()
    let mut padding = 22 - name.length()
    while padding > 0 {
      out = out + " "
      padding -= 1
    }
    out = out + code.text() + "  " + name + " " + code.description() + "\n"
  }
  out
}
