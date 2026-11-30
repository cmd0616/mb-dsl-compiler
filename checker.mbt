// 静态检查器：变量定义检查 + 除零常量检测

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
  }
}

/// 对语句数组做静态检查。
pub fn check(stmts : Array[Stmt]) -> CheckReport {
  let report = CheckReport::new()
  let defined : Map[String, Bool] = Map([])
  for stmt in stmts {
    match stmt {
      Let(name, value) => {
        check_expr(value, defined, report.errors)
        defined[name] = true
      }
      ExprStmt(expr) => check_expr(expr, defined, report.errors)
    }
  }
  report
}
