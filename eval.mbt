// 解释器：在环境 Map 上求值表达式与执行语句

fn value_of(expr : Expr, env : Map[String, Int]) -> Int {
  match expr {
    Num(n) => n
    BoolLit(b) => if b { 1 } else { 0 }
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
  }
}

/// 执行语句数组，返回最后一个表达式的值。
pub fn eval(stmts : Array[Stmt]) -> Int {
  let env : Map[String, Int] = Map([])
  let mut last = 0
  for stmt in stmts {
    match stmt {
      Let(name, value) => {
        env[name] = value_of(value, env)
        last = env[name]
      }
      ExprStmt(expr) => {
        last = value_of(expr, env)
      }
    }
  }
  last
}

/// 便捷入口：解析并求值源码字符串。
pub fn eval_source(src : String) -> Int {
  eval(parse(src))
}
