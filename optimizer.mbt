// 优化器：按可组合的 pass 管线在 AST 上做编译期优化

/// 支持的优化 pass。
#derive(Eq)
pub enum OptimizePass {
  ConstantFolding
  DeadLetElimination
}

/// 构造常量折叠 pass。
pub fn OptimizePass::constant_folding() -> OptimizePass {
  ConstantFolding
}

/// 构造死绑定消除 pass。
pub fn OptimizePass::dead_let() -> OptimizePass {
  DeadLetElimination
}

/// pass 名称。
pub fn OptimizePass::name(self : OptimizePass) -> String {
  match self {
    ConstantFolding => "constant-folding"
    DeadLetElimination => "dead-let-elimination"
  }
}

/// 默认优化 pass 序列。
pub fn default_passes() -> Array[OptimizePass] {
  [OptimizePass::constant_folding(), OptimizePass::dead_let()]
}

/// 优化统计信息。
#derive(Eq)
pub struct OptimizeStats {
  mut folded : Int
  mut simplified : Int
  mut eliminated : Int
}

/// 创建空统计。
pub fn OptimizeStats::new() -> OptimizeStats {
  { folded: 0, simplified: 0, eliminated: 0 }
}

/// 合并另一份统计。
pub fn OptimizeStats::merge(self : OptimizeStats, other : OptimizeStats) -> Unit {
  self.folded += other.folded
  self.simplified += other.simplified
  self.eliminated += other.eliminated
}

/// 是否发生过优化。
pub fn OptimizeStats::changed(self : OptimizeStats) -> Bool {
  self.folded > 0 || self.simplified > 0 || self.eliminated > 0
}

/// 优化动作总数。
pub fn OptimizeStats::total(self : OptimizeStats) -> Int {
  self.folded + self.simplified + self.eliminated
}

/// 折叠二元运算的两个操作数。
fn fold_binary(op : String, lhs : Expr, rhs : Expr) -> Int? {
  let a = fold_int(lhs)
  let b = fold_int(rhs)
  match (a, b) {
    (Some(x), Some(y)) => match op {
      "+" => Some(x + y)
      "-" => Some(x - y)
      "*" => Some(x * y)
      "/" => if y == 0 { None } else { Some(x / y) }
      _ => None
    }
    _ => None
  }
}

/// 尝试把表达式折叠为整数字面量，无法折叠返回 None。
/// BoolLit 与 Compare 产生 Bool，不作为整数参与折叠。
pub fn fold_int(expr : Expr) -> Int? {
  match expr {
    Num(n) => Some(n)
    BoolLit(_) => None
    StringLit(_) => None
    ArrayLit(_) => None
    Binary(op, lhs, rhs) => fold_binary(op, lhs, rhs)
    Compare(_, _, _) => None
    If(cond, then_e, else_e) => {
      match fold_typed(cond) {
        Some(BoolLit(true)) => fold_int(then_e)
        Some(BoolLit(false)) => fold_int(else_e)
        _ => None
      }
    }
    Var(_) => None
    Call(_, _) => None
    StructLit(_, _) => None
    FieldAccess(_, _) => None
  }
}

fn expr_same(left : Expr, right : Expr) -> Bool {
  match (left, right) {
    (Num(a), Num(b)) => a == b
    (BoolLit(a), BoolLit(b)) => a == b
    (StringLit(a), StringLit(b)) => a == b
    (Var(a), Var(b)) => a == b
    (Binary(a, l1, r1), Binary(b, l2, r2)) => a == b && expr_same(l1, l2) && expr_same(r1, r2)
    (Compare(a, l1, r1), Compare(b, l2, r2)) => a == b && expr_same(l1, l2) && expr_same(r1, r2)
    (If(c1, t1, e1), If(c2, t2, e2)) => expr_same(c1, c2) && expr_same(t1, t2) && expr_same(e1, e2)
    (Call(n1, a1), Call(n2, a2)) => {
      if n1 != n2 || a1.length() != a2.length() {
        return false
      }
      let mut i = 0
      while i < a1.length() {
        if !expr_same(a1[i], a2[i]) {
          return false
        }
        i += 1
      }
      true
    }
    (ArrayLit(a1), ArrayLit(a2)) => {
      if a1.length() != a2.length() {
        return false
      }
      let mut i = 0
      while i < a1.length() {
        if !expr_same(a1[i], a2[i]) {
          return false
        }
        i += 1
      }
      true
    }
    (StructLit(n1, f1), StructLit(n2, f2)) => {
      if n1 != n2 || f1.length() != f2.length() {
        return false
      }
      let mut i = 0
      while i < f1.length() {
        if f1[i].0 != f2[i].0 || !expr_same(f1[i].1, f2[i].1) {
          return false
        }
        i += 1
      }
      true
    }
    (FieldAccess(o1, f1), FieldAccess(o2, f2)) => f1 == f2 && expr_same(o1, o2)
    _ => false
  }
}

/// 保类型常量折叠：算术折叠为 Int，比较折叠为 Bool。
pub fn fold_typed(expr : Expr) -> Expr? {
  match expr {
    Num(_) | BoolLit(_) | StringLit(_) | ArrayLit(_) | Var(_) | Call(_, _) | StructLit(_, _) | FieldAccess(_, _) => None
    Binary(op, lhs, rhs) => {
      match fold_binary(op, lhs, rhs) {
        Some(n) => Some(Expr::num(n))
        None => None
      }
    }
    Compare(op, lhs, rhs) => {
      let a = fold_int(lhs)
      let b = fold_int(rhs)
      match (a, b) {
        (Some(x), Some(y)) => {
          if op == ">" {
            Some(Expr::bool(x > y))
          } else if op == "<" {
            Some(Expr::bool(x < y))
          } else {
            None
          }
        }
        _ => None
      }
    }
    If(cond, then_e, else_e) => {
      match fold_typed(cond) {
        Some(BoolLit(true)) => fold_typed(then_e)
        Some(BoolLit(false)) => fold_typed(else_e)
        _ => None
      }
    }
  }
}

fn optimize_args(args : Array[Expr]) -> (Array[Expr], Bool) {
  let result : Array[Expr] = []
  let mut changed = false
  for arg in args {
    let (new_arg, arg_changed) = optimize_expr(arg)
    result.push(new_arg)
    if arg_changed {
      changed = true
    }
  }
  (result, changed)
}

/// 对表达式做常量折叠，返回优化后的表达式与是否发生变化。
pub fn optimize_expr(expr : Expr) -> (Expr, Bool) {
  let folded = fold_typed(expr)
  match folded {
    Some(new_expr) => {
      if expr_same(expr, new_expr) {
        (expr, false)
      } else {
        (new_expr, true)
      }
    }
    None => match expr {
      Binary(op, lhs, rhs) => {
        let (new_lhs, l_changed) = optimize_expr(lhs)
        let (new_rhs, r_changed) = optimize_expr(rhs)
        (Expr::binary(op, new_lhs, new_rhs), l_changed || r_changed)
      }
      Compare(op, lhs, rhs) => {
        let (new_lhs, l_changed) = optimize_expr(lhs)
        let (new_rhs, r_changed) = optimize_expr(rhs)
        (Compare(op, new_lhs, new_rhs), l_changed || r_changed)
      }
      If(cond, then_e, else_e) => {
        let (new_cond, c_changed) = optimize_expr(cond)
        let (new_then, t_changed) = optimize_expr(then_e)
        let (new_else, e_changed) = optimize_expr(else_e)
        (If(new_cond, new_then, new_else), c_changed || t_changed || e_changed)
      }
      Call(name, args) => {
        let (new_args, args_changed) = optimize_args(args)
        (Expr::call(name, new_args), args_changed)
      }
      ArrayLit(items) => {
        let (new_items, items_changed) = optimize_args(items)
        (Expr::array(new_items), items_changed)
      }
      StructLit(name, fields) => {
        let new_fields : Array[(String, Expr)] = []
        let mut changed = false
        for field in fields {
          let (new_value, value_changed) = optimize_expr(field.1)
          new_fields.push((field.0, new_value))
          if value_changed {
            changed = true
          }
        }
        (Expr::struct_lit(name, new_fields), changed)
      }
      FieldAccess(_, _) => (expr, false)
      _ => (expr, false)
    }
  }
}

fn pass_constant_folding(stmts : Array[Stmt]) -> (Array[Stmt], OptimizeStats) {
  let result : Array[Stmt] = []
  let stats = OptimizeStats::new()
  for stmt in stmts {
    match stmt {
      Let(name, annotation, value) => {
        let (new_value, changed) = optimize_expr(value)
        result.push(Stmt::let_typed(name, annotation, new_value))
        if changed {
          stats.folded += 1
        }
      }
      ExprStmt(expr) => {
        let (new_expr, changed) = optimize_expr(expr)
        result.push(ExprStmt(new_expr))
        if changed {
          stats.simplified += 1
        }
      }
      FunctionDefinition(name, type_params, params, return_type, body) => {
        let (new_body, changed) = optimize_expr(body)
        result.push(Stmt::function_generic(name, type_params, params, return_type, new_body))
        if changed {
          stats.folded += 1
        }
      }
      StructDefinition(_, _) => result.push(stmt)
    }
  }
  (result, stats)
}

fn stmt_uses_variable(stmt : Stmt, name : String) -> Bool {
  match stmt {
    Let(_, _, value) => has_variable(value, name)
    ExprStmt(expr) => has_variable(expr, name)
    FunctionDefinition(_, _, _, _, body) => has_variable(body, name)
    StructDefinition(_, _) => false
  }
}

fn pass_dead_let(stmts : Array[Stmt]) -> (Array[Stmt], OptimizeStats) {
  let result : Array[Stmt] = []
  let stats = OptimizeStats::new()
  let mut i = 0
  while i < stmts.length() {
    let stmt = stmts[i]
    match stmt {
      Let(name, annotation, value) => {
        let mut used = false
        let mut j = i + 1
        while j < stmts.length() {
          if stmt_uses_variable(stmts[j], name) {
            used = true
          }
          j += 1
        }
        if i == stmts.length() - 1 || used {
          result.push(Stmt::let_typed(name, annotation, value))
        } else {
          stats.eliminated += 1
        }
      }
      _ => result.push(stmt)
    }
    i += 1
  }
  (result, stats)
}

/// 按指定 pass 序列优化语句数组。
pub fn optimize_with_passes(stmts : Array[Stmt], passes : Array[OptimizePass]) -> (Array[Stmt], OptimizeStats) {
  let stats = OptimizeStats::new()
  let mut current = stmts
  for pass in passes {
    let (next, pass_stats) = match pass {
      ConstantFolding => pass_constant_folding(current)
      DeadLetElimination => pass_dead_let(current)
    }
    current = next
    stats.merge(pass_stats)
  }
  (current, stats)
}

/// 使用默认 pass 序列优化语句数组。
pub fn optimize(stmts : Array[Stmt]) -> (Array[Stmt], OptimizeStats) {
  optimize_with_passes(stmts, default_passes())
}

/// 便捷入口：解析源码并优化。
pub fn optimize_source(src : String) -> (Array[Stmt], OptimizeStats) {
  optimize(parse(src))
}

/// 判断表达式是否已经是字面量。
pub fn is_literal(expr : Expr) -> Bool {
  match expr {
    Num(_) => true
    BoolLit(_) => true
    StringLit(_) => true
    ArrayLit(_) => true
    _ => false
  }
}

fn sum_node_counts(exprs : Array[Expr]) -> Int {
  let mut total = 0
  for expr in exprs {
    total += node_count(expr)
  }
  total
}

/// 计算表达式的 AST 节点数。
pub fn node_count(expr : Expr) -> Int {
  match expr {
    Num(_) | BoolLit(_) | StringLit(_) | Var(_) => 1
    Binary(_, lhs, rhs) => 1 + node_count(lhs) + node_count(rhs)
    Compare(_, lhs, rhs) => 1 + node_count(lhs) + node_count(rhs)
    If(cond, then_e, else_e) => 1 + node_count(cond) + node_count(then_e) + node_count(else_e)
    Call(_, args) => 1 + sum_node_counts(args)
    ArrayLit(items) => 1 + sum_node_counts(items)
    StructLit(_, fields) => {
      let values : Array[Expr] = []
      for field in fields {
        values.push(field.1)
      }
      1 + sum_node_counts(values)
    }
    FieldAccess(obj, _) => 1 + node_count(obj)
  }
}

/// 优化后是否减少了节点数。
pub fn reduces_nodes(before : Expr, after : Expr) -> Bool {
  node_count(after) < node_count(before)
}
