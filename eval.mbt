// 解释器：在环境 Map 上求值表达式与执行语句
// 兼容旧 API：仅处理整数表达式，新语法请优先使用 eval_value 管线。

fn value_of(expr : Expr, env : Map[String, Int]) -> Int {
  match expr {
    Num(n) => n
    BoolLit(b) => if b { 1 } else { 0 }
    StringLit(_) => 0
    ArrayLit(_) => 0
    Var(name) => env.get(name).unwrap_or(0)
    Binary(op, lhs, rhs) => {
      let a = value_of(lhs, env)
      let b = value_of(rhs, env)
      match op {
        "+" => a + b
        "-" => a - b
        "*" => a * b
        "/" => if b == 0 { 0 } else { a / b }
        _ => 0
      }
    }
    Compare(op, lhs, rhs) => {
      let a = value_of(lhs, env)
      let b = value_of(rhs, env)
      let ok = match op {
        ">" => a > b
        "<" => a < b
        _ => false
      }
      if ok { 1 } else { 0 }
    }
    If(cond, then_e, else_e) => {
      if value_of(cond, env) != 0 {
        value_of(then_e, env)
      } else {
        value_of(else_e, env)
      }
    }
    Call(_, _) => 0
    StructLit(_, _) => 0
    FieldAccess(_, _) => 0
  }
}

/// 执行语句数组，返回最后一个表达式的值。
pub fn eval(stmts : Array[Stmt]) -> Int {
  let env : Map[String, Int] = Map([])
  let mut last = 0
  for stmt in stmts {
    match stmt {
      Let(name, _, value) => {
        env[name] = value_of(value, env)
        last = env[name]
      }
      ExprStmt(expr) => {
        last = value_of(expr, env)
      }
      FunctionDefinition(_, _, _, _, _) => ()
      StructDefinition(_, _) => ()
    }
  }
  last
}

/// 便捷入口：解析并求值源码字符串。
pub fn eval_source(src : String) -> Int {
  eval(parse(src))
}
