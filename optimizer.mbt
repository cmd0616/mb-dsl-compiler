// 常量折叠优化器：在 AST 上做编译期常量计算

/// 优化统计信息。
#derive(Eq)
pub struct OptimizeStats {
  mut folded : Int
  mut simplified : Int
}

/// 创建空统计。
pub fn OptimizeStats::new() -> OptimizeStats {
  { folded: 0, simplified: 0 }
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
pub fn fold_int(expr : Expr) -> Int? {
  match expr {
    Num(n) => Some(n)
    BoolLit(b) => if b { Some(1) } else { Some(0) }
    Binary(op, lhs, rhs) => fold_binary(op, lhs, rhs)
    Compare(op, lhs, rhs) => {
      let a = fold_int(lhs)
      let b = fold_int(rhs)
      match (a, b) {
        (Some(x), Some(y)) => {
          if op == ">" && x > y {
            Some(1)
          } else if op == "<" && x < y {
            Some(1)
          } else if (op == ">" || op == "<") && x == y {
            Some(0)
          } else {
            None
          }
        }
        _ => None
      }
    }
    If(cond, then_e, else_e) => {
      let c = fold_int(cond)
      match c {
        Some(n) => if n != 0 { fold_int(then_e) } else { fold_int(else_e) }
        None => None
      }
    }
    Var(_) => None
  }
}

/// 保类型常量折叠：算术折叠为 Int，比较折叠为 Bool。
pub fn fold_typed(expr : Expr) -> Expr? {
  match expr {
    Num(_) => Some(expr)
    BoolLit(_) => Some(expr)
    Binary(_, _, _) => {
      match fold_int(expr) {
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
    Var(_) => None
  }
}

/// 对表达式做常量折叠，返回优化后的表达式与是否发生变化。
pub fn optimize_expr(expr : Expr) -> (Expr, Bool) {
  let folded = fold_typed(expr)
  match folded {
    Some(new_expr) => (new_expr, true)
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
      _ => (expr, false)
    }
  }
}

/// 优化整条语句数组。
pub fn optimize(stmts : Array[Stmt]) -> (Array[Stmt], OptimizeStats) {
  let result : Array[Stmt] = []
  let stats = OptimizeStats::new()
  for stmt in stmts {
    match stmt {
      Let(name, value) => {
        let (new_value, changed) = optimize_expr(value)
        result.push(Stmt::let_(name, new_value))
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
    }
  }
  (result, stats)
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
    _ => false
  }
}

/// 计算表达式的 AST 节点数。
pub fn node_count(expr : Expr) -> Int {
  match expr {
    Num(_) | BoolLit(_) | Var(_) => 1
    Binary(_, lhs, rhs) => 1 + node_count(lhs) + node_count(rhs)
    Compare(_, lhs, rhs) => 1 + node_count(lhs) + node_count(rhs)
    If(cond, then_e, else_e) => 1 + node_count(cond) + node_count(then_e) + node_count(else_e)
  }
}

/// 优化后是否减少了节点数。
pub fn reduces_nodes(before : Expr, after : Expr) -> Bool {
  node_count(after) < node_count(before)
}
