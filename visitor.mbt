// AST 遍历工具：通用访问器与统计功能

/// 表达式遍历结果统计。
#derive(Eq)
pub struct ExprStats {
  mut literals : Int
  mut variables : Int
  mut operations : Int
  mut conditionals : Int
}

/// 创建空统计。
pub fn ExprStats::new() -> ExprStats {
  { literals: 0, variables: 0, operations: 0, conditionals: 0 }
}

/// 统计总数。
pub fn ExprStats::total(self : ExprStats) -> Int {
  self.literals + self.variables + self.operations + self.conditionals
}

/// 遍历表达式并收集统计信息。
pub fn collect_stats(expr : Expr, stats : ExprStats) -> Unit {
  match expr {
    Num(_) => stats.literals += 1
    BoolLit(_) => stats.literals += 1
    Var(_) => stats.variables += 1
    Binary(_, lhs, rhs) => {
      stats.operations += 1
      collect_stats(lhs, stats)
      collect_stats(rhs, stats)
    }
    Compare(_, lhs, rhs) => {
      stats.operations += 1
      collect_stats(lhs, stats)
      collect_stats(rhs, stats)
    }
    If(cond, then_e, else_e) => {
      stats.conditionals += 1
      collect_stats(cond, stats)
      collect_stats(then_e, stats)
      collect_stats(else_e, stats)
    }
  }
}

/// 统计单个表达式的节点分布。
pub fn stats_of(expr : Expr) -> ExprStats {
  let stats = ExprStats::new()
  collect_stats(expr, stats)
  stats
}

/// 提取表达式中使用的所有变量名。
pub fn variables_in(expr : Expr) -> Array[String] {
  let result : Array[String] = []
  collect_variables(expr, result)
  let unique : Array[String] = []
  for name in result {
    let mut exists = false
    for u in unique {
      if u == name {
        exists = true
      }
    }
    if !exists {
      unique.push(name)
    }
  }
  unique
}

/// 递归收集变量名。
pub fn collect_variables(expr : Expr, result : Array[String]) -> Unit {
  match expr {
    Num(_) | BoolLit(_) => ()
    Var(name) => result.push(name)
    Binary(_, lhs, rhs) => {
      collect_variables(lhs, result)
      collect_variables(rhs, result)
    }
    Compare(_, lhs, rhs) => {
      collect_variables(lhs, result)
      collect_variables(rhs, result)
    }
    If(cond, then_e, else_e) => {
      collect_variables(cond, result)
      collect_variables(then_e, result)
      collect_variables(else_e, result)
    }
  }
}

/// 判断表达式是否包含变量。
pub fn has_variable(expr : Expr, name : String) -> Bool {
  let vars = variables_in(expr)
  let mut found = false
  for v in vars {
    if v == name {
      found = true
    }
  }
  found
}

/// 替换表达式中的变量为给定值。
pub fn substitute(expr : Expr, name : String, replacement : Expr) -> Expr {
  match expr {
    Num(n) => Expr::num(n)
    BoolLit(b) => Expr::bool(b)
    Var(var_name) => if var_name == name { replacement } else { Expr::variable(var_name) }
    Binary(op, lhs, rhs) => {
      Expr::binary(op, substitute(lhs, name, replacement), substitute(rhs, name, replacement))
    }
    Compare(op, lhs, rhs) => {
      Compare(op, substitute(lhs, name, replacement), substitute(rhs, name, replacement))
    }
    If(cond, then_e, else_e) => {
      If(
        substitute(cond, name, replacement),
        substitute(then_e, name, replacement),
        substitute(else_e, name, replacement),
      )
    }
  }
}

/// 计算表达式的最大嵌套深度。
pub fn depth_of(expr : Expr) -> Int {
  match expr {
    Num(_) | BoolLit(_) | Var(_) => 1
    Binary(_, lhs, rhs) => 1 + max_int(depth_of(lhs), depth_of(rhs))
    Compare(_, lhs, rhs) => 1 + max_int(depth_of(lhs), depth_of(rhs))
    If(cond, then_e, else_e) => 1 + max_int(depth_of(cond), max_int(depth_of(then_e), depth_of(else_e)))
  }
}

/// 判断表达式是否只包含常量（无变量）。
pub fn is_constant(expr : Expr) -> Bool {
  variables_in(expr).length() == 0
}
