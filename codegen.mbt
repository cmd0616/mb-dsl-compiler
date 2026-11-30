// 代码生成：把 AST 转换为 MoonBit 源码字符串

fn gen_expr(expr : Expr) -> String {
  match expr {
    Num(n) => n.to_string()
    BoolLit(b) => b.to_string()
    Var(name) => name
    Binary(op, lhs, rhs) => "(" + gen_expr(lhs) + " " + op + " " + gen_expr(rhs) + ")"
    Compare(op, lhs, rhs) => "(" + gen_expr(lhs) + " " + op + " " + gen_expr(rhs) + ")"
    If(cond, then_e, else_e) => {
      "if " + gen_expr(cond) + " { " + gen_expr(then_e) + " } else { " + gen_expr(else_e) + " }"
    }
  }
}

/// 生成 MoonBit 源码。
pub fn generate(stmts : Array[Stmt]) -> String {
  let mut out = "fn main() -> Unit {\n"
  for stmt in stmts {
    match stmt {
      Let(name, value) => {
        out = out + "  let " + name + " = " + gen_expr(value) + "\n"
      }
      ExprStmt(expr) => {
        out = out + "  let _ = " + gen_expr(expr) + "\n"
      }
    }
  }
  out = out + "}\n"
  out
}

/// 便捷入口：解析并生成源码字符串。
pub fn generate_source(src : String) -> String {
  generate(parse(src))
}
