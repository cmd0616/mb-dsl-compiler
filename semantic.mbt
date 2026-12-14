// 语义层：类型规则、调用检查、常量除零检查与语义诊断。

/// 静态语义类型。
#derive(Eq)
pub enum SemanticType {
  SInt
  SBool
  SString
  SArray
  SUnknown
}

/// 构造 Int 类型。
pub fn SemanticType::int_type() -> SemanticType {
  SInt
}

/// 构造 Bool 类型。
pub fn SemanticType::bool_type() -> SemanticType {
  SBool
}

/// 构造 String 类型。
pub fn SemanticType::string_type() -> SemanticType {
  SString
}

/// 构造 Array 类型。
pub fn SemanticType::array_type() -> SemanticType {
  SArray
}

/// 构造未知类型。
pub fn SemanticType::unknown() -> SemanticType {
  SUnknown
}

/// 类型名称。
pub fn SemanticType::name(self : SemanticType) -> String {
  match self {
    SInt => "Int"
    SBool => "Bool"
    SString => "String"
    SArray => "Array"
    SUnknown => "Unknown"
  }
}

/// 两条类型是否兼容。
pub fn SemanticType::compatible(self : SemanticType, other : SemanticType) -> Bool {
  self == other || self == SUnknown || other == SUnknown
}

/// 单条语义问题。
#derive(Eq)
pub struct SemanticIssue {
  code : String
  message : String
  statement : Int
}

/// 创建语义问题。
pub fn SemanticIssue::new(code : String, message : String, statement : Int) -> SemanticIssue {
  { code: code, message: message, statement: statement }
}

/// 问题转文本。
pub fn SemanticIssue::to_text(self : SemanticIssue) -> String {
  "error[" + self.code + "]: " + self.message + " @statement " + self.statement.to_string()
}

/// 语义报告。
pub struct SemanticReport {
  issues : Array[SemanticIssue]
}

/// 创建空语义报告。
pub fn SemanticReport::new() -> SemanticReport {
  { issues: [] }
}

/// 问题数量。
pub fn SemanticReport::len(self : SemanticReport) -> Int {
  self.issues.length()
}

/// 是否有错误。
pub fn SemanticReport::has_errors(self : SemanticReport) -> Bool {
  self.issues.length() > 0
}

/// 取第 index 条问题。
pub fn SemanticReport::at(self : SemanticReport, index : Int) -> SemanticIssue {
  if index >= 0 && index < self.issues.length() {
    self.issues[index]
  } else {
    SemanticIssue::new("E999", "index out of range", -1)
  }
}

/// 渲染语义报告。
pub fn SemanticReport::format(self : SemanticReport) -> String {
  let mut out = ""
  for issue in self.issues {
    out = out + issue.to_text() + "\n"
  }
  out
}

/// 类型环境。
pub struct SemanticEnv {
  types : Map[String, SemanticType]
}

/// 创建空类型环境。
pub fn SemanticEnv::new() -> SemanticEnv {
  { types: Map([]) }
}

/// 绑定变量类型。
pub fn SemanticEnv::set(self : SemanticEnv, name : String, ty : SemanticType) -> Unit {
  self.types[name] = ty
}

/// 查找变量类型。
pub fn SemanticEnv::get(self : SemanticEnv, name : String) -> SemanticType? {
  self.types.get(name)
}

/// 函数签名表。
pub struct FunctionSigTable {
  sigs : Map[String, Array[SemanticType]]
  results : Map[String, SemanticType]
}

/// 创建空函数签名表。
pub fn FunctionSigTable::new() -> FunctionSigTable {
  { sigs: Map([]), results: Map([]) }
}

/// 注册函数签名。
pub fn FunctionSigTable::register(
  self : FunctionSigTable,
  name : String,
  params : Array[SemanticType],
  result : SemanticType,
) -> Unit {
  self.sigs[name] = params
  self.results[name] = result
}

/// 查找参数类型。
pub fn FunctionSigTable::params(self : FunctionSigTable, name : String) -> Array[SemanticType]? {
  self.sigs.get(name)
}

/// 查找结果类型。
pub fn FunctionSigTable::result(self : FunctionSigTable, name : String) -> SemanticType {
  match self.results.get(name) {
    Some(ty) => ty
    None => SUnknown
  }
}

fn report_issue(report : SemanticReport, code : String, message : String, statement : Int) -> Unit {
  report.issues.push(SemanticIssue::new(code, message, statement))
}

fn type_ann_to_semantic(ty : TypeAnn) -> SemanticType {
  match ty {
    Unknown => SUnknown
    TInt => SInt
    TBool => SBool
    TString => SString
    TArray => SArray
  }
}

fn check_operands(
  op : String,
  expected : SemanticType,
  lhs : SemanticType,
  rhs : SemanticType,
  report : SemanticReport,
  statement : Int,
) -> Unit {
  if !lhs.compatible(expected) {
    report_issue(
      report,
      "E101",
      "operator '" + op + "' expects " + expected.name() + " lhs, got " + lhs.name(),
      statement,
    )
  }
  if !rhs.compatible(expected) {
    report_issue(
      report,
      "E102",
      "operator '" + op + "' expects " + expected.name() + " rhs, got " + rhs.name(),
      statement,
    )
  }
}

fn check_const_zero(expr : Expr, report : SemanticReport, statement : Int) -> Unit {
  match expr {
    Num(0) => report_issue(report, "E103", "division by zero", statement)
    _ => ()
  }
}

fn builtin_param_type(name : String, _index : Int) -> SemanticType {
  match name {
    "len" => SUnknown
    "first" => SArray
    "last" => SArray
    "sum_array" => SArray
    _ => SInt
  }
}

fn infer_array(
  items : Array[Expr],
  env : SemanticEnv,
  funcs : FunctionSigTable,
  report : SemanticReport,
  statement : Int,
) -> SemanticType {
  let mut element_type = SUnknown
  for item in items {
    let ty = infer(item, env, funcs, report, statement)
    if element_type == SUnknown {
      element_type = ty
    } else if !ty.compatible(element_type) {
      report_issue(
        report,
        "E022",
        "array elements have incompatible types: " + element_type.name() + " and " + ty.name(),
        statement,
      )
    }
  }
  SArray
}

fn infer_call(
  name : String,
  args : Array[Expr],
  env : SemanticEnv,
  funcs : FunctionSigTable,
  report : SemanticReport,
  statement : Int,
) -> SemanticType {
  let arg_types : Array[SemanticType] = []
  for arg in args {
    arg_types.push(infer(arg, env, funcs, report, statement))
  }
  let params = funcs.params(name)
  let builtin_arity = builtin_arity(name)
  if params == None && builtin_arity < 0 {
    report_issue(report, "E017", "unknown function: " + name, statement)
    return SUnknown
  }
  let expected_count = match params {
    Some(ps) => ps.length()
    None => builtin_arity
  }
  if expected_count != args.length() {
    report_issue(
      report,
      "E018",
      "function '" + name + "' expects " + expected_count.to_string() +
        " arguments, got " + args.length().to_string(),
      statement,
    )
    return SUnknown
  }
  let mut i = 0
  while i < args.length() {
    let expected = match params {
      Some(ps) => ps[i]
      None => builtin_param_type(name, i)
    }
    if !arg_types[i].compatible(expected) {
      report_issue(
        report,
        if i == 0 { "E101" } else { "E102" },
        "function '" + name + "' argument " + (i + 1).to_string() +
          " expects " + expected.name() + ", got " + arg_types[i].name(),
        statement,
      )
    }
    i += 1
  }
  funcs.result(name)
}

fn infer(
  expr : Expr,
  env : SemanticEnv,
  funcs : FunctionSigTable,
  report : SemanticReport,
  statement : Int,
) -> SemanticType {
  match expr {
    Num(_) => SInt
    BoolLit(_) => SBool
    StringLit(_) => SString
    ArrayLit(items) => infer_array(items, env, funcs, report, statement)
    Var(name) => {
      match env.get(name) {
        Some(ty) => ty
        None => {
          report_issue(report, "E001", "undefined variable: " + name, statement)
          SUnknown
        }
      }
    }
    Binary(op, lhs, rhs) => {
      let lt = infer(lhs, env, funcs, report, statement)
      let rt = infer(rhs, env, funcs, report, statement)
      check_operands(op, SInt, lt, rt, report, statement)
      if op == "/" {
        check_const_zero(rhs, report, statement)
      }
      SInt
    }
    Compare(op, lhs, rhs) => {
      let lt = infer(lhs, env, funcs, report, statement)
      let rt = infer(rhs, env, funcs, report, statement)
      check_operands(op, SInt, lt, rt, report, statement)
      SBool
    }
    If(cond, then_e, else_e) => {
      let ct = infer(cond, env, funcs, report, statement)
      if ct != SUnknown && ct != SBool {
        report_issue(
          report,
          "E104",
          "if condition expects Bool, got " + ct.name(),
          statement,
        )
      }
      let tt = infer(then_e, env, funcs, report, statement)
      let et = infer(else_e, env, funcs, report, statement)
      if !tt.compatible(et) {
        report_issue(
          report,
          "E105",
          "if branches have different types: " + tt.name() + " and " + et.name(),
          statement,
        )
      }
      tt
    }
    Call(name, args) => infer_call(name, args, env, funcs, report, statement)
  }
}

fn builtin_result_type(name : String) -> SemanticType {
  if name == "len" || name == "sum_array" {
    SInt
  } else if name == "first" || name == "last" {
    SUnknown
  } else {
    SInt
  }
}

fn builtin_names() -> Array[String] {
  let table = BuiltinTable::new()
  let result : Array[String] = []
  let mut i = 0
  while i < table.count() {
    result.push(table.at(i))
    i += 1
  }
  result
}

/// 对语句数组执行语义检查。
pub fn semantic_check(stmts : Array[Stmt]) -> SemanticReport {
  let report = SemanticReport::new()
  let env = SemanticEnv::new()
  let funcs = FunctionSigTable::new()
  for name in builtin_names() {
    let arity = builtin_arity(name)
    let params : Array[SemanticType] = []
    let mut i = 0
    while i < arity {
      params.push(builtin_param_type(name, i))
      i += 1
    }
    funcs.register(name, params, builtin_result_type(name))
  }
  for stmt in stmts {
    match stmt {
      FunctionDefinition(name, params, _) => {
        let param_types : Array[SemanticType] = []
        for param in params {
          param_types.push(type_ann_to_semantic(param.ty))
        }
        funcs.register(name, param_types, SUnknown)
        env.set(name, SUnknown)
      }
      _ => ()
    }
  }
  let mut statement = 0
  for stmt in stmts {
    match stmt {
      Let(name, annotation, value) => {
        let inferred = infer(value, env, funcs, report, statement)
        let expected = type_ann_to_semantic(annotation)
        if annotation != TypeAnn::unknown() && !inferred.compatible(expected) {
          report_issue(
            report,
            "E021",
            "annotation for '" + name + "' expects " + expected.name() +
              ", got " + inferred.name(),
            statement,
          )
        }
        env.set(name, if annotation == TypeAnn::unknown() { inferred } else { expected })
      }
      ExprStmt(expr) => {
        let _ = infer(expr, env, funcs, report, statement)
      }
      FunctionDefinition(name, params, body) => {
        let scope = SemanticEnv::new()
        let param_types : Array[SemanticType] = []
        for param in params {
          let ty = type_ann_to_semantic(param.ty)
          scope.set(param.name, ty)
          param_types.push(ty)
        }
        let result = infer(body, scope, funcs, report, statement)
        funcs.register(name, param_types, result)
        env.set(name, SUnknown)
      }
    }
    statement += 1
  }
  report
}

/// 从语义报告构建标准诊断包。
pub fn diagnostics_from_semantic(report : SemanticReport, source_map : SourceMap) -> DiagnosticBag {
  let bag = DiagnosticBag::new()
  let mut i = 0
  while i < report.issues.length() {
    let issue = report.issues[i]
    let position = source_map.position_of(issue.statement)
    bag.error(issue.code, issue.message, position)
    i += 1
  }
  bag
}

/// 渲染类型规则摘要。
pub fn render_type_rules() -> String {
  "Num          : Int\n" +
  "BoolLit      : Bool\n" +
  "StringLit    : String\n" +
  "ArrayLit     : Array\n" +
  "+ - * /      : Int x Int -> Int\n" +
  "> <          : Int x Int -> Bool\n" +
  "if           : Bool x T x T -> T\n" +
  "let : T      : value must match annotation\n" +
  "call         : builtin or user function\n" +
  "undefined    : E001\n" +
  "type error   : E101 / E102 / E104 / E105 / E021 / E022\n" +
  "div zero     : E103\n" +
  "call error   : E017 / E018 / E019\n" +
  "syntax error : E020 / E023\n"
}
