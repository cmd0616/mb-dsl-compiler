// 类型化求值器：基于 Value 类型系统的增强求值
// 第三阶段：所有运行时错误进入 DiagnosticBag，不再静默降级。
// 第四阶段：字符串、内置函数与自定义函数进入正式求值主路径。

/// 求值环境：变量名到 Value 的映射。
pub struct ValueEnv {
  values : Map[String, Value]
}

/// 创建空环境。
pub fn ValueEnv::new() -> ValueEnv {
  { values: Map([]) }
}

/// 绑定变量。
pub fn ValueEnv::set(self : ValueEnv, name : String, value : Value) -> Unit {
  self.values[name] = value
}

/// 查找变量。
pub fn ValueEnv::get(self : ValueEnv, name : String) -> Value? {
  self.values.get(name)
}

/// 变量是否存在。
pub fn ValueEnv::has(self : ValueEnv, name : String) -> Bool {
  match self.values.get(name) {
    Some(_) => true
    None => false
  }
}

/// 环境大小。
pub fn ValueEnv::len(self : ValueEnv) -> Int {
  self.values.length()
}

/// 求值结果：值与运行时诊断。
pub struct EvalOutcome {
  value : Value
  diagnostics : DiagnosticBag
}

/// 创建求值结果。
pub fn EvalOutcome::new(value : Value, diagnostics : DiagnosticBag) -> EvalOutcome {
  { value: value, diagnostics: diagnostics }
}

/// 求值是否成功。
pub fn EvalOutcome::success(self : EvalOutcome) -> Bool {
  !self.diagnostics.has_errors()
}

fn call_depth_limit() -> Int {
  32
}

fn builtin_expected_type(name : String, _index : Int) -> String {
  match builtin_param_category(name) {
    "unknown" => "Unknown"
    "array" => "Array"
    _ => "Int"
  }
}

fn validate_builtin_args(
  name : String,
  args : Array[Value],
  diagnostics : DiagnosticBag,
  position : Int,
) -> Unit {
  let mut i = 0
  while i < args.length() {
    let arg = args[i]
    let expected = builtin_expected_type(name, i)
    let mut ok = true
    if expected == "Int" {
      ok = arg.matches(ValueKind::int_type())
    } else if expected == "Array" {
      ok = arg.matches(ValueKind::array_type())
    } else {
      ok = arg.matches(ValueKind::array_type()) || arg.matches(ValueKind::string_type())
    }
    if !ok {
      diagnostics.error(
        if i == 0 { DiagnosticCode::type_mismatch_lhs().text() } else { DiagnosticCode::type_mismatch_rhs().text() },
        "function '" + name + "' argument " + (i + 1).to_string() +
          " expects " + expected + ", got " + arg.kind().name(),
        position,
      )
    }
    i += 1
  }
}

fn eval_args(
  args : Array[Expr],
  env : ValueEnv,
  diagnostics : DiagnosticBag,
  funcs : FunctionTable,
  position : Int,
  depth : Int,
) -> Array[Value] {
  let values : Array[Value] = []
  for arg in args {
    values.push(eval_expr_diag(arg, env, diagnostics, position, funcs, depth))
  }
  values
}

fn eval_call_diag(
  name : String,
  args : Array[Expr],
  env : ValueEnv,
  diagnostics : DiagnosticBag,
  funcs : FunctionTable,
  position : Int,
  depth : Int,
) -> Value {
  let values = eval_args(args, env, diagnostics, funcs, position, depth)
  if depth >= call_depth_limit() {
    diagnostics.error(DiagnosticCode::call_depth_exceeded().text(), "call depth exceeded in function: " + name, position)
    return Value::int(0)
  }
  // 用户定义函数优先于内置函数，允许覆盖如 first/len 等内置名。
  match funcs.lookup(name) {
    Some(func) => {
      if func.params.length() != values.length() {
        diagnostics.error(
          DiagnosticCode::call_arity_mismatch().text(),
          "function '" + name + "' expects " + func.params.length().to_string() +
            " arguments, got " + values.length().to_string(),
          position,
        )
        return Value::int(0)
      }
      let local_scope = ValueEnv::new()
      let mut i = 0
      while i < func.params.length() {
        local_scope.set(func.params[i].name, values[i])
        i += 1
      }
      return eval_expr_diag(func.body, local_scope, diagnostics, position, funcs, depth + 1)
    }
    None => ()
  }
  let arity = builtin_arity(name)
  if arity >= 0 {
    if arity != values.length() {
      diagnostics.error(
        DiagnosticCode::call_arity_mismatch().text(),
        "function '" + name + "' expects " + arity.to_string() +
          " arguments, got " + values.length().to_string(),
        position,
      )
      return Value::int(0)
    }
    validate_builtin_args(name, values, diagnostics, position)
    return call_builtin(name, values)
  }
  diagnostics.error(DiagnosticCode::unknown_function().text(), "unknown function: " + name, position)
  Value::int(0)
}

fn eval_expr_diag(
  expr : Expr,
  env : ValueEnv,
  diagnostics : DiagnosticBag,
  position : Int,
  funcs : FunctionTable,
  depth : Int,
) -> Value {
  match expr {
    Num(n) => Value::int(n)
    BoolLit(b) => Value::bool(b)
    StringLit(text) => Value::string(text)
    ArrayLit(items) => Value::array(eval_args(items, env, diagnostics, funcs, position, depth))
    StructLit(name, fields) => {
      let values : Array[(String, Value)] = []
      for field in fields {
        let value = eval_value_with_functions(field.1, env, funcs, position)
        values.push((field.0, value.value))
        diagnostics.merge(value.diagnostics)
      }
      Value::struct_val(name, values)
    }
    FieldAccess(obj, field) => {
      let value = eval_expr_diag(obj, env, diagnostics, position, funcs, depth)
      match value.field(field) {
        Some(v) => v
        None => {
          diagnostics.error(DiagnosticCode::unknown_field().text(), "unknown field '" + field + "'", position)
          Value::int(0)
        }
      }
    }
    Var(name) => {
      match env.get(name) {
        Some(v) => v
        None => {
          diagnostics.error(DiagnosticCode::undefined_variable().text(), "undefined variable: " + name, position)
          Value::int(0)
        }
      }
    }
    Binary(op, lhs, rhs) => {
      let lv = eval_expr_diag(lhs, env, diagnostics, position, funcs, depth)
      let rv = eval_expr_diag(rhs, env, diagnostics, position, funcs, depth)
      if !lv.matches(ValueKind::int_type()) {
        diagnostics.error(
          DiagnosticCode::type_mismatch_lhs().text(),
          "operator '" + op + "' expects Int lhs, got " + lv.kind().name(),
          position,
        )
      }
      if !rv.matches(ValueKind::int_type()) {
        diagnostics.error(
          DiagnosticCode::type_mismatch_rhs().text(),
          "operator '" + op + "' expects Int rhs, got " + rv.kind().name(),
          position,
        )
      }
      if op != "+" && op != "-" && op != "*" && op != "/" {
        diagnostics.error(DiagnosticCode::unknown_operator().text(), "unknown operator: " + op, position)
        Value::int(0)
      } else if !lv.matches(ValueKind::int_type()) || !rv.matches(ValueKind::int_type()) {
        Value::int(0)
      } else {
        let a = lv.as_int()
        let b = rv.as_int()
        match op {
          "+" => Value::int(a + b)
          "-" => Value::int(a - b)
          "*" => Value::int(a * b)
          "/" => {
            if b == 0 {
              diagnostics.error(DiagnosticCode::division_by_zero().text(), "division by zero", position)
              Value::int(0)
            } else {
              Value::int(a / b)
            }
          }
          _ => Value::int(0)
        }
      }
    }
    Compare(op, lhs, rhs) => {
      let lv = eval_expr_diag(lhs, env, diagnostics, position, funcs, depth)
      let rv = eval_expr_diag(rhs, env, diagnostics, position, funcs, depth)
      if !lv.matches(ValueKind::int_type()) {
        diagnostics.error(
          DiagnosticCode::type_mismatch_lhs().text(),
          "operator '" + op + "' expects Int lhs, got " + lv.kind().name(),
          position,
        )
      }
      if !rv.matches(ValueKind::int_type()) {
        diagnostics.error(
          DiagnosticCode::type_mismatch_rhs().text(),
          "operator '" + op + "' expects Int rhs, got " + rv.kind().name(),
          position,
        )
      }
      if op != ">" && op != "<" {
        diagnostics.error(DiagnosticCode::unknown_operator().text(), "unknown comparison operator: " + op, position)
        Value::bool(false)
      } else if !lv.matches(ValueKind::int_type()) || !rv.matches(ValueKind::int_type()) {
        Value::bool(false)
      } else {
        let a = lv.as_int()
        let b = rv.as_int()
        Value::bool(if op == ">" { a > b } else { a < b })
      }
    }
    If(cond, then_e, else_e) => {
      let cv = eval_expr_diag(cond, env, diagnostics, position, funcs, depth)
      if !cv.matches(ValueKind::bool_type()) {
        diagnostics.error(
          DiagnosticCode::invalid_condition().text(),
          "if condition expects Bool, got " + cv.kind().name(),
          position,
        )
      }
      if cv.as_bool() {
        eval_expr_diag(then_e, env, diagnostics, position, funcs, depth)
      } else {
        eval_expr_diag(else_e, env, diagnostics, position, funcs, depth)
      }
    }
    Call(name, args) => eval_call_diag(name, args, env, diagnostics, funcs, position, depth)
  }
}

fn eval_value_in(expr : Expr, env : ValueEnv, funcs : FunctionTable) -> Value {
  let diagnostics = DiagnosticBag::new()
  eval_expr_diag(expr, env, diagnostics, 0, funcs, 0)
}

/// 在环境中求值表达式，返回 Value（兼容旧 API，错误按中性值处理）。
pub fn eval_value(expr : Expr, env : ValueEnv) -> Value {
  eval_value_in(expr, env, FunctionTable::new())
}

/// 在环境中求值表达式，返回带诊断的结果。
pub fn eval_value_with_diagnostics(expr : Expr, env : ValueEnv, position : Int) -> EvalOutcome {
  eval_value_with_functions(expr, env, FunctionTable::new(), position)
}

/// 使用函数表在环境中求值表达式，返回带诊断的结果。
pub fn eval_value_with_functions(
  expr : Expr,
  env : ValueEnv,
  funcs : FunctionTable,
  position : Int,
) -> EvalOutcome {
  let diagnostics = DiagnosticBag::new()
  let value = eval_expr_diag(expr, env, diagnostics, position, funcs, 0)
  EvalOutcome::new(value, diagnostics)
}

/// 执行语句数组，返回最后一个表达式的值（兼容旧 API）。
pub fn eval_value_stmts(stmts : Array[Stmt]) -> Value {
  eval_value_stmts_with_diagnostics(stmts, SourceMap::new()).value
}

/// 执行语句数组，返回带诊断的结果。
pub fn eval_value_stmts_with_diagnostics(stmts : Array[Stmt], source_map : SourceMap) -> EvalOutcome {
  eval_value_stmts_with_functions(stmts, source_map, FunctionTable::from_stmts(stmts))
}

/// 使用显式函数表执行语句数组，返回带诊断的结果。
pub fn eval_value_stmts_with_functions(
  stmts : Array[Stmt],
  source_map : SourceMap,
  funcs : FunctionTable,
) -> EvalOutcome {
  let env = ValueEnv::new()
  let diagnostics = DiagnosticBag::new()
  let mut last = Value::int(0)
  let mut statement = 0
  for stmt in stmts {
    let position = source_map.position_of(statement)
    match stmt {
      Let(name, _, value) => {
        let outcome = eval_value_with_functions(value, env, funcs, position)
        last = outcome.value
        env.set(name, last)
        diagnostics.merge(outcome.diagnostics)
      }
      ExprStmt(expr) => {
        let outcome = eval_value_with_functions(expr, env, funcs, position)
        last = outcome.value
        diagnostics.merge(outcome.diagnostics)
      }
      FunctionDefinition(_, _, _, _, _) => ()
      StructDefinition(_, _) => ()
    }
    statement += 1
  }
  EvalOutcome::new(last, diagnostics)
}

/// 便捷入口：解析源码并用 Value 系统求值。
pub fn eval_value_source(src : String) -> Value {
  let source_map = SourceMap::from_source(src)
  eval_value_stmts_with_diagnostics(parse(src), source_map).value
}

/// 执行语句并返回环境快照（变量名列表和值列表）。
pub fn eval_with_trace(stmts : Array[Stmt]) -> (ValueEnv, Array[String]) {
  let env = ValueEnv::new()
  let funcs = FunctionTable::from_stmts(stmts)
  let bindings : Array[String] = []
  for stmt in stmts {
    match stmt {
      Let(name, _, value) => {
        let v = eval_value_in(value, env, funcs)
        env.set(name, v)
        bindings.push(name + "=" + v.to_text())
      }
      ExprStmt(expr) => {
        let v = eval_value_in(expr, env, funcs)
        bindings.push("result=" + v.to_text())
      }
      FunctionDefinition(_, _, _, _, _) => ()
      StructDefinition(_, _) => ()
    }
  }
  (env, bindings)
}

fn call_result_type(name : String) -> String {
  if builtin_result_category(name) == "element" {
    "Unknown"
  } else {
    "Int"
  }
}

/// 类型推断：返回表达式的静态类型名（兼容旧 API）。
pub fn infer_type(expr : Expr, env : ValueEnv) -> String {
  match expr {
    Num(_) => "Int"
    BoolLit(_) => "Bool"
    StringLit(_) => "String"
    ArrayLit(_) => "Array"
    Var(name) => {
      match env.get(name) {
        Some(v) => {
          let struct_name = v.struct_name()
          if struct_name.length() > 0 { struct_name } else { v.kind().name() }
        }
        None => "Unknown"
      }
    }
    Binary(_, _, _) => "Int"
    Compare(_, _, _) => "Bool"
    If(_, then_e, _) => infer_type(then_e, env)
    Call(name, _) => call_result_type(name)
    StructLit(name, _) => name
    FieldAccess(obj, field) => {
      let obj_value = eval_value(obj, env)
      match obj_value.field(field) {
        Some(v) => {
          let struct_name = obj_value.struct_name()
          if struct_name.length() > 0 { struct_name } else { v.kind().name() }
        }
        None => "Unknown"
      }
    }
  }
}
