// 类型化求值器：基于 Value 类型系统的增强求值
// 第三阶段：所有运行时错误进入 DiagnosticBag，不再静默降级。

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

fn eval_expr_diag(expr : Expr, env : ValueEnv, diagnostics : DiagnosticBag, position : Int) -> Value {
  match expr {
    Num(n) => Value::int(n)
    BoolLit(b) => Value::bool(b)
    Var(name) => {
      match env.get(name) {
        Some(v) => v
        None => {
          diagnostics.error("E001", "undefined variable: " + name, position)
          Value::int(0)
        }
      }
    }
    Binary(op, lhs, rhs) => {
      let lv = eval_expr_diag(lhs, env, diagnostics, position)
      let rv = eval_expr_diag(rhs, env, diagnostics, position)
      if !lv.matches(ValueKind::int_type()) {
        diagnostics.error(
          "E101",
          "operator '" + op + "' expects Int lhs, got " + lv.kind().name(),
          position,
        )
      }
      if !rv.matches(ValueKind::int_type()) {
        diagnostics.error(
          "E102",
          "operator '" + op + "' expects Int rhs, got " + rv.kind().name(),
          position,
        )
      }
      if op != "+" && op != "-" && op != "*" && op != "/" {
        diagnostics.error("E106", "unknown operator: " + op, position)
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
              diagnostics.error("E103", "division by zero", position)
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
      let lv = eval_expr_diag(lhs, env, diagnostics, position)
      let rv = eval_expr_diag(rhs, env, diagnostics, position)
      if !lv.matches(ValueKind::int_type()) {
        diagnostics.error(
          "E101",
          "operator '" + op + "' expects Int lhs, got " + lv.kind().name(),
          position,
        )
      }
      if !rv.matches(ValueKind::int_type()) {
        diagnostics.error(
          "E102",
          "operator '" + op + "' expects Int rhs, got " + rv.kind().name(),
          position,
        )
      }
      if op != ">" && op != "<" {
        diagnostics.error("E106", "unknown comparison operator: " + op, position)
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
      let cv = eval_expr_diag(cond, env, diagnostics, position)
      if !cv.matches(ValueKind::bool_type()) {
        diagnostics.error(
          "E104",
          "if condition expects Bool, got " + cv.kind().name(),
          position,
        )
      }
      if cv.as_bool() {
        eval_expr_diag(then_e, env, diagnostics, position)
      } else {
        eval_expr_diag(else_e, env, diagnostics, position)
      }
    }
  }
}

/// 在环境中求值表达式，返回 Value（兼容旧 API，错误按中性值处理）。
pub fn eval_value(expr : Expr, env : ValueEnv) -> Value {
  let diagnostics = DiagnosticBag::new()
  eval_expr_diag(expr, env, diagnostics, 0)
}

/// 在环境中求值表达式，返回带诊断的结果。
pub fn eval_value_with_diagnostics(expr : Expr, env : ValueEnv, position : Int) -> EvalOutcome {
  let diagnostics = DiagnosticBag::new()
  let value = eval_expr_diag(expr, env, diagnostics, position)
  EvalOutcome::new(value, diagnostics)
}

/// 执行语句数组，返回最后一个表达式的值（兼容旧 API）。
pub fn eval_value_stmts(stmts : Array[Stmt]) -> Value {
  eval_value_stmts_with_diagnostics(stmts, SourceMap::new()).value
}

/// 执行语句数组，返回带诊断的结果。
pub fn eval_value_stmts_with_diagnostics(stmts : Array[Stmt], source_map : SourceMap) -> EvalOutcome {
  let env = ValueEnv::new()
  let diagnostics = DiagnosticBag::new()
  let mut last = Value::int(0)
  let mut statement = 0
  for stmt in stmts {
    let position = source_map.position_of(statement)
    match stmt {
      Let(name, value) => {
        let outcome = eval_value_with_diagnostics(value, env, position)
        last = outcome.value
        env.set(name, last)
        let mut i = 0
        while i < outcome.diagnostics.len() {
          diagnostics.add(outcome.diagnostics.at(i))
          i += 1
        }
      }
      ExprStmt(expr) => {
        let outcome = eval_value_with_diagnostics(expr, env, position)
        last = outcome.value
        let mut i = 0
        while i < outcome.diagnostics.len() {
          diagnostics.add(outcome.diagnostics.at(i))
          i += 1
        }
      }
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
  let bindings : Array[String] = []
  for stmt in stmts {
    match stmt {
      Let(name, value) => {
        let v = eval_value(value, env)
        env.set(name, v)
        bindings.push(name + "=" + v.to_text())
      }
      ExprStmt(expr) => {
        let v = eval_value(expr, env)
        bindings.push("result=" + v.to_text())
      }
    }
  }
  (env, bindings)
}

/// 类型推断：返回表达式的静态类型名（兼容旧 API）。
pub fn infer_type(expr : Expr, env : ValueEnv) -> String {
  match expr {
    Num(_) => "Int"
    BoolLit(_) => "Bool"
    Var(name) => {
      match env.get(name) {
        Some(v) => v.kind().name()
        None => "Unknown"
      }
    }
    Binary(_, _, _) => "Int"
    Compare(_, _, _) => "Bool"
    If(_, then_e, _) => infer_type(then_e, env)
  }
}
