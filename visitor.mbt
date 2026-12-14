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
    StringLit(_) => stats.literals += 1
    ArrayLit(items) => {
      stats.literals += 1
      for item in items {
        collect_stats(item, stats)
      }
    }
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
    Call(_, args) => {
      stats.operations += 1
      for arg in args {
        collect_stats(arg, stats)
      }
    }
    StructLit(_, fields) => {
      stats.literals += 1
      for field in fields {
        collect_stats(field.1, stats)
      }
    }
    FieldAccess(obj, _) => {
      stats.operations += 1
      collect_stats(obj, stats)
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
    Num(_) | BoolLit(_) | StringLit(_) => ()
    ArrayLit(items) => {
      for item in items {
        collect_variables(item, result)
      }
    }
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
    Call(_, args) => {
      for arg in args {
        collect_variables(arg, result)
      }
    }
    StructLit(_, fields) => {
      for field in fields {
        collect_variables(field.1, result)
      }
    }
    FieldAccess(obj, _) => collect_variables(obj, result)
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
    StringLit(text) => Expr::string(text)
    ArrayLit(items) => {
      let new_items : Array[Expr] = []
      for item in items {
        new_items.push(substitute(item, name, replacement))
      }
      Expr::array(new_items)
    }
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
    Call(call_name, args) => {
      let new_args : Array[Expr] = []
      for arg in args {
        new_args.push(substitute(arg, name, replacement))
      }
      Expr::call(call_name, new_args)
    }
    StructLit(struct_name, fields) => {
      let new_fields : Array[(String, Expr)] = []
      for field in fields {
        new_fields.push((field.0, substitute(field.1, name, replacement)))
      }
      Expr::struct_lit(struct_name, new_fields)
    }
    FieldAccess(obj, field) => Expr::field(substitute(obj, name, replacement), field)
  }
}

fn max_arg_depth(args : Array[Expr]) -> Int {
  let mut deepest = 0
  for arg in args {
    let d = depth_of(arg)
    if d > deepest {
      deepest = d
    }
  }
  deepest
}

/// 计算表达式的最大嵌套深度。
pub fn depth_of(expr : Expr) -> Int {
  match expr {
    Num(_) | BoolLit(_) | StringLit(_) | Var(_) => 1
    ArrayLit(items) => 1 + max_arg_depth(items)
    Binary(_, lhs, rhs) => 1 + max_int(depth_of(lhs), depth_of(rhs))
    Compare(_, lhs, rhs) => 1 + max_int(depth_of(lhs), depth_of(rhs))
    If(cond, then_e, else_e) => 1 + max_int(depth_of(cond), max_int(depth_of(then_e), depth_of(else_e)))
    Call(_, args) => 1 + max_arg_depth(args)
    StructLit(_, fields) => {
      let values : Array[Expr] = []
      for field in fields {
        values.push(field.1)
      }
      1 + max_arg_depth(values)
    }
    FieldAccess(obj, _) => 1 + depth_of(obj)
  }
}

/// 判断表达式中是否存在函数调用。
pub fn has_call(expr : Expr) -> Bool {
  match expr {
    Call(_, _) => true
    ArrayLit(items) => {
      let mut found = false
      for item in items {
        if has_call(item) {
          found = true
        }
      }
      found
    }
    Binary(_, lhs, rhs) => has_call(lhs) || has_call(rhs)
    Compare(_, lhs, rhs) => has_call(lhs) || has_call(rhs)
    If(cond, then_e, else_e) => has_call(cond) || has_call(then_e) || has_call(else_e)
    StructLit(_, fields) => {
      let mut found = false
      for field in fields {
        if has_call(field.1) {
          found = true
        }
      }
      found
    }
    FieldAccess(obj, _) => has_call(obj)
    _ => false
  }
}

/// 判断表达式是否只包含常量（无变量、无调用）。
pub fn is_constant(expr : Expr) -> Bool {
  variables_in(expr).length() == 0 && !has_call(expr)
}
