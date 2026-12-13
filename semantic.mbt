// 语义层：类型规则、常量除零检查与语义诊断。

/// 静态语义类型。
#derive(Eq)
pub enum SemanticType {
  SInt
  SBool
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

/// 构造未知类型。
pub fn SemanticType::unknown() -> SemanticType {
  SUnknown
}

/// 类型名称。
pub fn SemanticType::name(self : SemanticType) -> String {
  match self {
    SInt => "Int"
    SBool => "Bool"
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

fn report_issue(report : SemanticReport, code : String, message : String, statement : Int) -> Unit {
  report.issues.push(SemanticIssue::new(code, message, statement))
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

fn infer(expr : Expr, env : SemanticEnv, report : SemanticReport, statement : Int) -> SemanticType {
  match expr {
    Num(_) => SInt
    BoolLit(_) => SBool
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
      let lt = infer(lhs, env, report, statement)
      let rt = infer(rhs, env, report, statement)
      check_operands(op, SInt, lt, rt, report, statement)
      if op == "/" {
        check_const_zero(rhs, report, statement)
      }
      SInt
    }
    Compare(op, lhs, rhs) => {
      let lt = infer(lhs, env, report, statement)
      let rt = infer(rhs, env, report, statement)
      check_operands(op, SInt, lt, rt, report, statement)
      SBool
    }
    If(cond, then_e, else_e) => {
      let ct = infer(cond, env, report, statement)
      if ct != SUnknown && ct != SBool {
        report_issue(
          report,
          "E104",
          "if condition expects Bool, got " + ct.name(),
          statement,
        )
      }
      let tt = infer(then_e, env, report, statement)
      let et = infer(else_e, env, report, statement)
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
  }
}

/// 对语句数组执行语义检查。
pub fn semantic_check(stmts : Array[Stmt]) -> SemanticReport {
  let report = SemanticReport::new()
  let env = SemanticEnv::new()
  let mut statement = 0
  for stmt in stmts {
    match stmt {
      Let(name, value) => {
        let ty = infer(value, env, report, statement)
        env.set(name, ty)
      }
      ExprStmt(expr) => {
        let _ = infer(expr, env, report, statement)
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
  "Num        : Int\n" +
  "BoolLit    : Bool\n" +
  "+ - * /    : Int x Int -> Int\n" +
  "> <        : Int x Int -> Bool\n" +
  "if         : Bool x T x T -> T\n" +
  "undefined  : E001\n" +
  "type error : E101 / E102 / E104 / E105\n" +
  "div zero   : E103\n"
}
