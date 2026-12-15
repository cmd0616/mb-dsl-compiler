// 代码生成：把 AST 转换为可编译的 MoonBit 源码

fn moonbit_type(ty : TypeAnn) -> String {
  match ty {
    Unknown => "Int"
    TInt => "Int"
    TBool => "Bool"
    TString => "String"
    TArray(element) => "Array[" + moonbit_type(element) + "]"
    TNamed(name) => name
    TVar(name) => name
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

fn array_element_of(type_name : String) -> String {
  let chars = type_name.to_array()
  let mut start = -1
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '[' && start == -1 {
      start = i
    }
    i += 1
  }
  if start >= 0 && chars.length() - 1 > start {
    String::from_array(chars[start + 1:chars.length() - 1])
  } else {
    "Int"
  }
}

fn infer_array_element(items : Array[Expr], types : Map[String, String]) -> String {
  let mut element = "?"
  for item in items {
    let ty = infer_codegen_type(item, types)
    if ty == "?" {
      continue
    }
    if element == "?" {
      element = ty
    } else if element != ty {
      element = "?"
    }
  }
  if element == "?" {
    "Int"
  } else {
    element
  }
}

fn infer_codegen_type(expr : Expr, types : Map[String, String]) -> String {
  match expr {
    Num(_) | Binary(_, _, _) => "Int"
    BoolLit(_) | Compare(_, _, _) => "Bool"
    StringLit(_) => "String"
    ArrayLit(items) => "Array[" + infer_array_element(items, types) + "]"
    Var(name) => types.get(name).unwrap_or("Int")
    If(_, then_e, _) => infer_codegen_type(then_e, types)
    Call("len", _) => "Int"
    Call("sum_array", _) => "Int"
    Call("first", args) => {
      if args.length() > 0 {
        array_element_of(infer_codegen_type(args[0], types))
      } else {
        "Int"
      }
    }
    Call("last", args) => {
      if args.length() > 0 {
        array_element_of(infer_codegen_type(args[0], types))
      } else {
        "Int"
      }
    }
    Call(_, _) => "Int"
    StructLit(name, _) => name
    FieldAccess(_, _) => "?"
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
        Some("mb_len_generic")
      }
    }
    "first" => Some("mb_first_generic")
    "last" => Some("mb_last_generic")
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
    StructLit(name, fields) => {
      let parts : Array[String] = []
      for field in fields {
        parts.push(field.0 + ": " + gen_expr(field.1, types))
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
      name + "::{ " + out + " }"
    }
    FieldAccess(obj, field) => gen_expr(obj, types) + "." + field
  }
}

fn inferred_return_type(expr : Expr, types : Map[String, String]) -> String {
  match expr {
    If(_, then_e, _) => inferred_return_type(then_e, types)
    _ => infer_codegen_type(expr, types)
  }
}

fn gen_function(
  name : String,
  type_params : Array[String],
  params : Array[Param],
  return_type : TypeAnn,
  body : Expr,
  types : Map[String, String],
) -> String {
  let mut signature = ""
  let mut i = 0
  while i < params.length() {
    if i > 0 {
      signature = signature + ", "
    }
    signature = signature + params[i].name + " : " + moonbit_type(params[i].ty)
    i += 1
  }
  let result_type = if return_type == TypeAnn::unknown() {
    inferred_return_type(body, types)
  } else {
    moonbit_type(return_type)
  }
  let mut generic_prefix = "fn "
  if type_params.length() > 0 {
    let mut params_text = ""
    let mut j = 0
    while j < type_params.length() {
      if j > 0 {
        params_text = params_text + ", "
      }
      params_text = params_text + type_params[j]
      j += 1
    }
    generic_prefix = "fn[" + params_text + "] "
  }
  generic_prefix + name + "(" + signature + ") -> " + result_type +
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
      FunctionDefinition(_, _, _, _, body) => helper_name_for_expr(body, types, result)
      StructDefinition(_, _) => ()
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
    "mb_len_generic" => "fn[T] mb_len_generic(v : Array[T]) -> Int { v.length() }\n"
    "mb_len_string" => "fn mb_len_string(v : String) -> Int { v.length() }\n"
    "mb_first_generic" =>
      "fn[T] mb_first_generic(v : Array[T]) -> T {\n" +
      "  if v.length() > 0 { v[0] } else { panic() }\n" +
      "}\n"
    "mb_last_generic" =>
      "fn[T] mb_last_generic(v : Array[T]) -> T {\n" +
      "  if v.length() > 0 { v[v.length() - 1] } else { panic() }\n" +
      "}\n"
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
      FunctionDefinition(name, type_params, params, return_type, body) => {
        out = out + gen_function(name, type_params, params, return_type, body, types) + "\n"
      }
      StructDefinition(name, fields) => {
        out = out + "struct " + name + " {\n"
        for field in fields {
          out = out + "  " + field.name + " : " + moonbit_type(field.ty) + "\n"
        }
        out = out + "}\n\n"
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
      FunctionDefinition(_, _, _, _, _) => ()
      StructDefinition(_, _) => ()
    }
  }
  out = out + "}\n"
  out
}

/// 便捷入口：解析并生成源码字符串。
pub fn generate_source(src : String) -> String {
  generate(parse(src))
}
