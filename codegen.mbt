// 代码生成：把 AST 转换为可编译的 MoonBit 源码

fn moonbit_type(ty : TypeAnn) -> String {
  match ty {
    Unknown => "Int"
    TInt => "Int"
    TBool => "Bool"
    TString => "String"
    TArray => "Array[Int]"
  }
}

fn quote_moonbit(text : String) -> String {
  let buf : Array[Char] = []
  for c in text.to_array() {
    if c == '\n' {
      buf.push('\\')
      buf.push('n')
    } else if c == '\t' {
      buf.push('\\')
      buf.push('t')
    } else if c == '"' {
      buf.push('\\')
      buf.push('"')
    } else if c == '\\' {
      buf.push('\\')
      buf.push('\\')
    } else {
      buf.push(c)
    }
  }
  "\"" + String::from_array(buf) + "\""
}

fn infer_codegen_type(expr : Expr, types : Map[String, String]) -> String {
  match expr {
    Num(_) | Binary(_, _, _) => "Int"
    BoolLit(_) | Compare(_, _, _) => "Bool"
    StringLit(_) => "String"
    ArrayLit(_) => "Array[Int]"
    Var(name) => types.get(name).unwrap_or("Int")
    If(_, then_e, _) => infer_codegen_type(then_e, types)
    Call(_, _) => "Int"
  }
}

fn gen_args(args : Array[Expr], types : Map[String, String]) -> String {
  let parts : Array[String] = []
  for arg in args {
    parts.push(gen_expr(arg, types))
  }
  let mut out = ""
  let mut i = 0
  while i < parts.length() {
    if i > 0 {
      out = out + ", "
    }
    out = out + parts[i]
    i += 1
  }
  out
}

fn helper_name_for_call(
  name : String,
  args : Array[Expr],
  types : Map[String, String],
) -> String? {
  match name {
    "abs" => Some("mb_abs")
    "max" => Some("mb_max")
    "min" => Some("mb_min")
    "sum" => Some("mb_sum")
    "sum_array" => Some("mb_sum_array")
    "len" => {
      if args.length() > 0 && infer_codegen_type(args[0], types) == "String" {
        Some("mb_len_string")
      } else {
        Some("mb_len_array")
      }
    }
    "first" => Some("mb_first")
    "last" => Some("mb_last")
    _ => None
  }
}

fn gen_call(name : String, args : Array[Expr], types : Map[String, String]) -> String {
  let rendered = gen_args(args, types)
  match helper_name_for_call(name, args, types) {
    Some(helper) => helper + "(" + rendered + ")"
    None => name + "(" + rendered + ")"
  }
}

fn gen_expr(expr : Expr, types : Map[String, String]) -> String {
  match expr {
    Num(n) => n.to_string()
    BoolLit(b) => b.to_string()
    StringLit(text) => quote_moonbit(text)
    ArrayLit(items) => "[" + gen_args(items, types) + "]"
    Var(name) => name
    Binary(op, lhs, rhs) => {
      "(" + gen_expr(lhs, types) + " " + op + " " + gen_expr(rhs, types) + ")"
    }
    Compare(op, lhs, rhs) => {
      "(" + gen_expr(lhs, types) + " " + op + " " + gen_expr(rhs, types) + ")"
    }
    If(cond, then_e, else_e) => {
      "if " + gen_expr(cond, types) + " { " + gen_expr(then_e, types) +
        " } else { " + gen_expr(else_e, types) + " }"
    }
    Call(name, args) => gen_call(name, args, types)
  }
}

fn inferred_return_type(expr : Expr, types : Map[String, String]) -> String {
  match expr {
    If(_, then_e, _) => inferred_return_type(then_e, types)
    _ => infer_codegen_type(expr, types)
  }
}

fn gen_function(name : String, params : Array[Param], body : Expr, types : Map[String, String]) -> String {
  let mut signature = ""
  let mut i = 0
  while i < params.length() {
    if i > 0 {
      signature = signature + ", "
    }
    signature = signature + params[i].name + " : " + moonbit_type(params[i].ty)
    i += 1
  }
  "fn " + name + "(" + signature + ") -> " + inferred_return_type(body, types) +
    " {\n  " + gen_expr(body, types) + "\n}\n"
}

fn push_unique(items : Array[String], value : String) -> Unit {
  for item in items {
    if item == value {
      return ()
    }
  }
  items.push(value)
}

fn helper_name_for_expr(expr : Expr, types : Map[String, String], result : Array[String]) -> Unit {
  match expr {
    Call(name, args) => {
      match helper_name_for_call(name, args, types) {
        Some(helper) => push_unique(result, helper)
        None => ()
      }
      for arg in args {
        helper_name_for_expr(arg, types, result)
      }
    }
    ArrayLit(items) => {
      for item in items {
        helper_name_for_expr(item, types, result)
      }
    }
    Binary(_, lhs, rhs) => {
      helper_name_for_expr(lhs, types, result)
      helper_name_for_expr(rhs, types, result)
    }
    Compare(_, lhs, rhs) => {
      helper_name_for_expr(lhs, types, result)
      helper_name_for_expr(rhs, types, result)
    }
    If(cond, then_e, else_e) => {
      helper_name_for_expr(cond, types, result)
      helper_name_for_expr(then_e, types, result)
      helper_name_for_expr(else_e, types, result)
    }
    _ => ()
  }
}

fn collect_helper_names(stmts : Array[Stmt], types : Map[String, String], result : Array[String]) -> Unit {
  for stmt in stmts {
    match stmt {
      Let(name, annotation, value) => {
        helper_name_for_expr(value, types, result)
        let inferred = if annotation == TypeAnn::unknown() {
          infer_codegen_type(value, types)
        } else {
          moonbit_type(annotation)
        }
        types[name] = inferred
      }
      ExprStmt(expr) => helper_name_for_expr(expr, types, result)
      FunctionDefinition(_, _, body) => helper_name_for_expr(body, types, result)
    }
  }
}

fn helper_definition(name : String) -> String {
  match name {
    "mb_abs" => "fn mb_abs(v : Int) -> Int { if v < 0 { -v } else { v } }\n"
    "mb_max" => "fn mb_max(a : Int, b : Int) -> Int { if a > b { a } else { b } }\n"
    "mb_min" => "fn mb_min(a : Int, b : Int) -> Int { if a < b { a } else { b } }\n"
    "mb_sum" => "fn mb_sum(a : Int, b : Int) -> Int { a + b }\n"
    "mb_sum_array" =>
      "fn mb_sum_array(v : Array[Int]) -> Int {\n" +
      "  let mut total = 0\n" +
      "  for item in v {\n" +
      "    total += item\n" +
      "  }\n" +
      "  total\n" +
      "}\n"
    "mb_len_array" => "fn mb_len_array(v : Array[Int]) -> Int { v.length() }\n"
    "mb_len_string" => "fn mb_len_string(v : String) -> Int { v.length() }\n"
    "mb_first" => "fn mb_first(v : Array[Int]) -> Int { if v.length() > 0 { v[0] } else { 0 } }\n"
    "mb_last" => "fn mb_last(v : Array[Int]) -> Int { if v.length() > 0 { v[v.length() - 1] } else { 0 } }\n"
    _ => ""
  }
}

fn render_helpers(names : Array[String]) -> String {
  let mut out = ""
  for name in names {
    out = out + helper_definition(name)
  }
  out
}

/// 生成 MoonBit 源码。
pub fn generate(stmts : Array[Stmt]) -> String {
  let types : Map[String, String] = Map([])
  let helpers : Array[String] = []
  collect_helper_names(stmts, types, helpers)

  let mut out = ""
  if helpers.length() > 0 {
    out = out + render_helpers(helpers) + "\n"
  }
  for stmt in stmts {
    match stmt {
      FunctionDefinition(name, params, body) => {
        out = out + gen_function(name, params, body, types) + "\n"
      }
      _ => ()
    }
  }
  out = out + "fn main() -> Unit {\n"
  for stmt in stmts {
    match stmt {
      Let(name, annotation, value) => {
        let prefix = if annotation == TypeAnn::unknown() {
          "let " + name
        } else {
          "let " + name + " : " + moonbit_type(annotation)
        }
        out = out + "  " + prefix + " = " + gen_expr(value, types) + "\n"
      }
      ExprStmt(expr) => {
        out = out + "  let _ = " + gen_expr(expr, types) + "\n"
      }
      FunctionDefinition(_, _, _) => ()
    }
  }
  out = out + "}\n"
  out
}

/// 便捷入口：解析并生成源码字符串。
pub fn generate_source(src : String) -> String {
  generate(parse(src))
}
