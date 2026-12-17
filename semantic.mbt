// 语义层：类型规则、调用检查、常量除零检查与语义诊断。

/// 静态语义类型，Array 携带元素类型。
#derive(Eq)
pub enum SemanticType {
  SInt
  SBool
  SString
  SArray(SemanticType)
  SNamed(String)
  SVar(String)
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

/// 构造元素类型未知的 Array（兼容旧 API）。
pub fn SemanticType::array_type() -> SemanticType {
  SArray(SUnknown)
}

/// 构造带元素类型的 Array。
pub fn SemanticType::array_of(element : SemanticType) -> SemanticType {
  SArray(element)
}

/// 构造类型变量。
pub fn SemanticType::var_(name : String) -> SemanticType {
  SVar(name)
}

/// 构造未知类型。
pub fn SemanticType::unknown() -> SemanticType {
  SUnknown
}

/// 构造命名结构体类型。
pub fn SemanticType::named(name : String) -> SemanticType {
  SNamed(name)
}

/// 是否为未知类型。
pub fn SemanticType::is_unknown(self : SemanticType) -> Bool {
  self == SUnknown
}

/// 类型名称。
pub fn SemanticType::name(self : SemanticType) -> String {
  match self {
    SInt => "Int"
    SBool => "Bool"
    SString => "String"
    SArray(SUnknown) => "Array"
    SArray(element) => "Array[" + element.name() + "]"
    SNamed(name) => name
    SVar(name) => name
    SUnknown => "Unknown"
  }
}

fn array_compatible(left : SemanticType, right : SemanticType) -> Bool {
  left == SUnknown || right == SUnknown || left.compatible(right)
}

/// 动态上下文中的类型兼容：Unknown 仅用于未注解参数与前向引用。
pub fn SemanticType::compatible(self : SemanticType, other : SemanticType) -> Bool {
  match (self, other) {
    (SArray(a), SArray(b)) => array_compatible(a, b)
    (SVar(_), _) => true
    (_, SVar(_)) => true
    _ => self == other || self == SUnknown || other == SUnknown
  }
}

/// 显式注解上下文中的严格兼容：Unknown 不再无条件兼容所有类型。
pub fn SemanticType::strict_compatible(self : SemanticType, expected : SemanticType) -> Bool {
  if expected == SUnknown {
    return true
  }
  if self == SUnknown {
    return false
  }
  match (self, expected) {
    (SArray(a), SArray(b)) => b == SUnknown || a == SUnknown || a.strict_compatible(b)
    (SVar(_), _) => true
    (_, SVar(_)) => true
    _ => self == expected
  }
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
    SemanticIssue::new(DiagnosticCode::internal().text(), "index out of range", -1)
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
  structs : Map[String, Array[Param]]
}

/// 创建空类型环境。
pub fn SemanticEnv::new() -> SemanticEnv {
  { types: Map([]), structs: Map([]) }
}

/// 注册结构体字段定义。
pub fn SemanticEnv::register_struct(self : SemanticEnv, name : String, fields : Array[Param]) -> Unit {
  self.structs[name] = fields
}

/// 查找结构体字段类型。
pub fn SemanticEnv::field_type(self : SemanticEnv, name : String, field : String) -> SemanticType? {
  match self.structs.get(name) {
    Some(fields) => {
      for param in fields {
        if param.name == field {
          return Some(type_ann_to_semantic(param.ty))
        }
      }
      None
    }
    None => None
  }
}

/// 结构体是否存在。
pub fn SemanticEnv::has_struct(self : SemanticEnv, name : String) -> Bool {
  match self.structs.get(name) {
    Some(_) => true
    None => false
  }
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
  type_params : Map[String, Array[String]]
}

/// 创建空函数签名表。
pub fn FunctionSigTable::new() -> FunctionSigTable {
  { sigs: Map([]), results: Map([]), type_params: Map([]) }
}

/// 注册函数签名。
pub fn FunctionSigTable::register(
  self : FunctionSigTable,
  name : String,
  params : Array[SemanticType],
  result : SemanticType,
) -> Unit {
  self.register_with_type_params(name, params, result, [])
}

/// 注册函数签名（含泛型类型参数）。
pub fn FunctionSigTable::register_with_type_params(
  self : FunctionSigTable,
  name : String,
  params : Array[SemanticType],
  result : SemanticType,
  type_params : Array[String],
) -> Unit {
  self.sigs[name] = params
  self.results[name] = result
  self.type_params[name] = type_params
}

/// 查找函数的泛型类型参数。
pub fn FunctionSigTable::generic_params(self : FunctionSigTable, name : String) -> Array[String] {
  match self.type_params.get(name) {
    Some(params) => params
    None => []
  }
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

fn semantic_type_from_name(name : String) -> SemanticType {
  if name == "Int" {
    SInt
  } else if name == "Bool" {
    SBool
  } else if name == "String" {
    SString
  } else if name.has_prefix("Array[") && name.has_suffix("]") {
    SArray(semantic_type_from_name(name[6:name.length() - 1].to_owned()))
  } else if name == "Array" {
    SArray(SUnknown)
  } else if name.length() > 0 && name != "Unknown" {
    SNamed(name)
  } else {
    SUnknown
  }
}

/// 在给定变量与函数上下文中推断表达式类型名。
/// 该入口与 `semantic_check` 共享 `SemanticEnv` / `FunctionSigTable`。
pub fn semantic_type_of_expr(
  expr : Expr,
  bindings : Array[(String, String)],
  funcs : FunctionTable,
) -> String {
  let env = SemanticEnv::new()
  for binding in bindings {
    env.set(binding.0, semantic_type_from_name(binding.1))
  }
  let sigs = FunctionSigTable::new()
  for name in builtin_names() {
    let params : Array[SemanticType] = []
    let mut i = 0
    while i < builtin_arity(name) {
      params.push(builtin_param_type(name, i))
      i += 1
    }
    sigs.register(name, params, builtin_result_type(name, []))
  }
  for name in funcs.binding_names() {
    match funcs.lookup(name) {
      Some(def) => {
        let params : Array[SemanticType] = []
        for param in def.params {
          params.push(type_ann_to_semantic(param.ty))
        }
        sigs.register_with_type_params(name, params, type_ann_to_semantic(def.return_type), def.type_params)
      }
      None => ()
    }
  }
  let report = SemanticReport::new()
  infer(expr, env, sigs, report, 0).name()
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
    TArray(element) => SArray(type_ann_to_semantic(element))
    TNamed(name) => SNamed(name)
    TVar(name) => SVar(name)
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
      DiagnosticCode::type_mismatch_lhs().text(),
      "operator '" + op + "' expects " + expected.name() + " lhs, got " + lhs.name(),
      statement,
    )
  }
  if !rhs.compatible(expected) {
    report_issue(
      report,
      DiagnosticCode::type_mismatch_rhs().text(),
      "operator '" + op + "' expects " + expected.name() + " rhs, got " + rhs.name(),
      statement,
    )
  }
}

fn check_const_zero(expr : Expr, report : SemanticReport, statement : Int) -> Unit {
  match expr {
    Num(0) => report_issue(report, DiagnosticCode::division_by_zero().text(), "division by zero", statement)
    _ => ()
  }
}

fn builtin_param_type(name : String, _index : Int) -> SemanticType {
  match builtin_param_category(name) {
    "unknown" => SUnknown
    "array" => SArray(SUnknown)
    _ => SInt
  }
}

fn merge_element_type(current : SemanticType, next : SemanticType) -> SemanticType {
  if current == SUnknown {
    return next
  }
  if next == SUnknown {
    return current
  }
  match (current, next) {
    (SArray(SUnknown), SArray(_)) => next
    (_, SArray(SUnknown)) => current
    _ => current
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
    if ty == SUnknown {
      continue
    }
    if element_type == SUnknown {
      element_type = ty
    } else if !ty.compatible(element_type) {
      report_issue(
        report,
        DiagnosticCode::array_element_mismatch().text(),
        "array elements have incompatible types: " + element_type.name() + " and " + ty.name(),
        statement,
      )
    } else {
      element_type = merge_element_type(element_type, ty)
    }
  }
  SArray(element_type)
}

/// 在类型 t 中把类型变量替换为对应实参类型。
fn instantiate_type(t : SemanticType, vars : Array[String], actuals : Array[SemanticType]) -> SemanticType {
  match t {
    SVar(name) => {
      let mut i = 0
      while i < vars.length() && i < actuals.length() {
        if vars[i] == name {
          return actuals[i]
        }
        i += 1
      }
      t
    }
    SArray(element) => SArray(instantiate_type(element, vars, actuals))
    _ => t
  }
}

/// 从函数参数声明类型与实参类型中推导各类型变量的实际类型。
fn infer_type_arguments(
  declared : Array[SemanticType],
  actuals : Array[SemanticType],
  vars : Array[String],
) -> Array[SemanticType] {
  let result : Array[SemanticType] = []
  for type_var in vars {
    let mut found = SUnknown
    let mut i = 0
    while i < declared.length() && i < actuals.length() {
      if declared[i] == SVar(type_var) {
        found = actuals[i]
        break
      }
      if declared[i] == SArray(SVar(type_var)) {
        found = SArray(actuals[i])
        break
      }
      i += 1
    }
    result.push(found)
  }
  result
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
    report_issue(report, DiagnosticCode::unknown_function().text(), "unknown function: " + name, statement)
    return SUnknown
  }
  let expected_count = match params {
    Some(ps) => ps.length()
    None => builtin_arity
  }
  if expected_count != args.length() {
    report_issue(
      report,
      DiagnosticCode::call_arity_mismatch().text(),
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
        if i == 0 { DiagnosticCode::type_mismatch_lhs().text() } else { DiagnosticCode::type_mismatch_rhs().text() },
        "function '" + name + "' argument " + (i + 1).to_string() +
          " expects " + expected.name() + ", got " + arg_types[i].name(),
        statement,
      )
    }
    i += 1
  }
  match params {
    Some(declared) => {
      let generic_params = funcs.generic_params(name)
      if generic_params.length() > 0 {
        let type_args = infer_type_arguments(declared, arg_types, generic_params)
        return instantiate_type(funcs.result(name), generic_params, type_args)
      }
    }
    None => ()
  }
  if builtin_arity >= 0 {
    return builtin_result_type(name, arg_types)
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
          report_issue(report, DiagnosticCode::undefined_variable().text(), "undefined variable: " + name, statement)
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
      if !ct.compatible(SBool) {
        report_issue(
          report,
          DiagnosticCode::invalid_condition().text(),
          "if condition expects Bool, got " + ct.name(),
          statement,
        )
      }
      let tt = infer(then_e, env, funcs, report, statement)
      let et = infer(else_e, env, funcs, report, statement)
      if !tt.compatible(et) {
        report_issue(
          report,
          DiagnosticCode::branch_type_mismatch().text(),
          "if branches have different types: " + tt.name() + " and " + et.name(),
          statement,
        )
      }
      tt
    }
    Call(name, args) => infer_call(name, args, env, funcs, report, statement)
    StructLit(name, fields) => {
      if !env.has_struct(name) {
        report_issue(report, DiagnosticCode::unknown_struct().text(), "unknown struct type: " + name, statement)
      } else {
        for field in fields {
          match env.field_type(name, field.0) {
            None => report_issue(
              report,
              DiagnosticCode::unknown_field().text(),
              "unknown field '" + field.0 + "' in struct " + name,
              statement,
            )
            Some(_) => ()
          }
        }
      }
      SNamed(name)
    }
    FieldAccess(obj, field) => {
      let obj_type = infer(obj, env, funcs, report, statement)
      match obj_type {
        SNamed(name) => {
          match env.field_type(name, field) {
            Some(ty) => ty
            None => {
              report_issue(
                report,
                DiagnosticCode::unknown_field().text(),
                "unknown field '" + field + "' in struct " + name,
                statement,
              )
              SUnknown
            }
          }
        }
        _ => {
          report_issue(report, DiagnosticCode::invalid_field_access().text(), "field access requires a struct value", statement)
          SUnknown
        }
      }
    }
  }
}

fn builtin_result_type(name : String, arg_types : Array[SemanticType]) -> SemanticType {
  if builtin_result_category(name) == "element" {
    if arg_types.length() > 0 {
      match arg_types[0] {
        SArray(element) => element
        _ => SUnknown
      }
    } else {
      SUnknown
    }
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
    funcs.register(name, params, builtin_result_type(name, []))
  }
  for stmt in stmts {
    match stmt {
      FunctionDefinition(name, type_params, params, return_type, _) => {
        let param_types : Array[SemanticType] = []
        for param in params {
          param_types.push(type_ann_to_semantic(param.ty))
        }
        let result_type = type_ann_to_semantic(return_type)
        funcs.register_with_type_params(name, param_types, result_type, type_params)
        env.set(name, result_type)
      }
      StructDefinition(name, fields) => {
        env.register_struct(name, fields)
        env.set(name, SNamed(name))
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
        if annotation != TypeAnn::unknown() && !inferred.strict_compatible(expected) {
          report_issue(
            report,
            DiagnosticCode::annotation_mismatch().text(),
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
      FunctionDefinition(name, type_params, params, return_type, body) => {
        let scope = SemanticEnv::new()
        for stmt_def in stmts {
          match stmt_def {
            StructDefinition(struct_name, struct_fields) => {
              scope.register_struct(struct_name, struct_fields)
            }
            _ => ()
          }
        }
        let param_types : Array[SemanticType] = []
        for param in params {
          let ty = type_ann_to_semantic(param.ty)
          scope.set(param.name, ty)
          param_types.push(ty)
        }
        let inferred = infer(body, scope, funcs, report, statement)
        let expected = type_ann_to_semantic(return_type)
        if return_type != TypeAnn::unknown() && !inferred.strict_compatible(expected) {
          report_issue(
            report,
            DiagnosticCode::return_annotation_mismatch().text(),
            "function '" + name + "' expects return type " + expected.name() +
              ", got " + inferred.name(),
            statement,
          )
        }
        let result_type = if return_type == TypeAnn::unknown() { inferred } else { expected }
        funcs.register_with_type_params(name, param_types, result_type, type_params)
        env.set(name, result_type)
      }
      StructDefinition(_, _) => ()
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
  "ArrayLit     : Array[T]\n" +
  "+ - * /      : Int x Int -> Int\n" +
  "> <          : Int x Int -> Bool\n" +
  "if           : Bool x T x T -> T\n" +
  "let : T      : value must strictly match annotation\n" +
  "fn -> T      : body must strictly match return annotation\n" +
  "call         : builtin or user function\n" +
  "undefined    : E001\n" +
  "type error   : E101 / E102 / E104 / E105 / E021 / E022 / E024\n" +
  "div zero     : E103\n" +
  "call error   : E017 / E018 / E019\n" +
  "syntax error : E020 / E023\n"
}
