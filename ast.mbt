// 抽象语法树：表达式 Expr 与语句 Stmt

/// 表达式节点。
pub enum Expr {
  Num(Int)
  BoolLit(Bool)
  Var(String)
  Binary(String, Expr, Expr)
  Compare(String, Expr, Expr)
  If(Expr, Expr, Expr)
}

/// 语句节点。
pub enum Stmt {
  Let(String, Expr)
  ExprStmt(Expr)
}

/// 构造整数字面量表达式。
pub fn Expr::num(n : Int) -> Expr {
  Num(n)
}

/// 构造布尔字面量表达式。
pub fn Expr::bool(b : Bool) -> Expr {
  BoolLit(b)
}

/// 构造变量表达式。
pub fn Expr::variable(name : String) -> Expr {
  Var(name)
}

/// 构造二元运算表达式。
pub fn Expr::binary(op : String, lhs : Expr, rhs : Expr) -> Expr {
  Binary(op, lhs, rhs)
}

/// 构造比较表达式。
pub fn Expr::if_expr(cond : Expr, then_e : Expr, else_e : Expr) -> Expr {
  If(cond, then_e, else_e)
}

/// 构造 let 语句。
pub fn Stmt::let_(name : String, value : Expr) -> Stmt {
  Let(name, value)
}

/// 构造表达式语句。
pub fn Stmt::expr_stmt(expr : Expr) -> Stmt {
  ExprStmt(expr)
}
