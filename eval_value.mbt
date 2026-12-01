// 类型化求值器：基于 Value 类型系统的增强求值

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

/// 在环境中求值表达式，返回 Value。
pub fn eval_value(expr : Expr, env : ValueEnv) -> Value {
  match expr {
    Num(n) => Value::int(n)
    BoolLit(b) => Value::bool(b)
    Var(name) => {
      let found = env.get(name)
      match found {
        Some(v) => v
        None => Value::int(0)
      }
    }
    Binary(op, lhs, rhs) => {
      let a = eval_value(lhs, env).as_int()
      let b = eval_value(rhs, env).as_int()
      let result = match op {
        "+" => a + b
        "-" => a - b
        "*" => a * b
        "/" => if b == 0 { 0 } else { a / b }
        _ => 0
      }
      Value::int(result)
    }
    Compare(op, lhs, rhs) => {
      let a = eval_value(lhs, env).as_int()
      let b = eval_value(rhs, env).as_int()
      let ok = if op == ">" {
        a > b
      } else if op == "<" {
        a < b
      } else {
        false
      }
      Value::bool(ok)
    }
    If(cond, then_e, else_e) => {
      let c = eval_value(cond, env).as_bool()
      if c {
        eval_value(then_e, env)
      } else {
        eval_value(else_e, env)
      }
    }
  }
}

/// 执行语句数组，返回最后一个表达式的值。
pub fn eval_value_stmts(stmts : Array[Stmt]) -> Value {
  let env = ValueEnv::new()
  let mut last = Value::int(0)
  for stmt in stmts {
    match stmt {
      Let(name, value) => {
        let v = eval_value(value, env)
        env.set(name, v)
        last = v
      }
      ExprStmt(expr) => {
        last = eval_value(expr, env)
      }
    }
  }
  last
}

/// 便捷入口：解析源码并用 Value 系统求值。
pub fn eval_value_source(src : String) -> Value {
  eval_value_stmts(parse(src))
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

/// 类型推断：返回表达式的静态类型名。
pub fn infer_type(expr : Expr, env : ValueEnv) -> String {
  match expr {
    Num(_) => "Int"
    BoolLit(_) => "Bool"
    Var(name) => {
      let found = env.get(name)
      match found {
        Some(v) => v.kind().name()
        None => "Unknown"
      }
    }
    Binary(_, _, _) => "Int"
    Compare(_, _, _) => "Bool"
    If(_, then_e, _) => infer_type(then_e, env)
  }
}
