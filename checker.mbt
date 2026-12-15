// 静态检查器（兼容旧 API）：基础提示与未定义变量检查。

/// 检查结果。
#derive(Eq)
pub struct CheckReport {
  errors : Array[String]
}

/// 创建空报告。
pub fn CheckReport::new() -> CheckReport {
  { errors: [] }
}

/// 获取错误数量。
pub fn CheckReport::len(self : CheckReport) -> Int {
  self.errors.length()
}

fn check_expr(expr : Expr, defined : Map[String, Bool], errors : Array[String]) -> Unit {
  match expr {
    Num(n) => {
      if n == 0 {
        errors.push("warning: zero literal")
      }
    }
    BoolLit(_) => ()
    StringLit(_) => ()
    ArrayLit(items) => {
      for item in items {
        check_expr(item, defined, errors)
      }
    }
    Var(name) => {
      if !defined.get(name).unwrap_or(false) {
        errors.push("undefined variable: " + name)
      }
    }
    Binary(op, lhs, rhs) => {
      check_expr(lhs, defined, errors)
      check_expr(rhs, defined, errors)
      if op == "/" {
        errors.push("note: division operation")
      }
    }
    Compare(_, lhs, rhs) => {
      check_expr(lhs, defined, errors)
      check_expr(rhs, defined, errors)
    }
    If(cond, then_e, else_e) => {
      check_expr(cond, defined, errors)
      check_expr(then_e, defined, errors)
      check_expr(else_e, defined, errors)
    }
    Call(_, args) => {
      for arg in args {
        check_expr(arg, defined, errors)
      }
    }
    StructLit(_, fields) => {
      for field in fields {
        check_expr(field.1, defined, errors)
      }
    }
    FieldAccess(obj, _) => check_expr(obj, defined, errors)
  }
}

/// 对语句数组做静态检查。
pub fn check(stmts : Array[Stmt]) -> CheckReport {
  let report = CheckReport::new()
  let defined : Map[String, Bool] = Map([])
  for stmt in stmts {
    match stmt {
      Let(name, _, value) => {
        check_expr(value, defined, report.errors)
        defined[name] = true
      }
      ExprStmt(expr) => check_expr(expr, defined, report.errors)
      FunctionDefinition(name, _, _, _, _) => defined[name] = true
      StructDefinition(name, _) => defined[name] = true
    }
  }
  report
}
