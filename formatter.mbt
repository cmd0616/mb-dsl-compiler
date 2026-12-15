// AST 格式化器：把表达式和语句渲染为规范化的源码文本

/// 格式化选项：控制缩进宽度与是否省略多余括号。
pub struct FormatOptions {
  indent : Int
  compact : Bool
}

/// 默认格式化选项。
pub fn FormatOptions::default() -> FormatOptions {
  { indent: 2, compact: false }
}

/// 自定义缩进宽度。
pub fn FormatOptions::with_indent(width : Int) -> FormatOptions {
  { indent: width, compact: false }
}

/// 紧凑模式选项。
pub fn FormatOptions::compact() -> FormatOptions {
  { indent: 2, compact: true }
}

/// 生成 n 个空格的缩进。
fn make_indent(n : Int) -> String {
  let mut out = ""
  let mut i = 0
  while i < n {
    out = out + " "
    i += 1
  }
  out
}

fn escaped_string(text : String) -> String {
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

fn join_text(items : Array[String], separator : String) -> String {
  let mut out = ""
  let mut i = 0
  while i < items.length() {
    if i > 0 {
      out = out + separator
    }
    out = out + items[i]
    i += 1
  }
  out
}

fn format_args(args : Array[Expr], opts : FormatOptions) -> String {
  let parts : Array[String] = []
  for arg in args {
    parts.push(format_expr(arg, opts))
  }
  join_text(parts, if opts.compact { "," } else { ", " })
}

fn format_params(params : Array[Param]) -> String {
  let parts : Array[String] = []
  for param in params {
    if param.ty == TypeAnn::unknown() {
      parts.push(param.name)
    } else {
      parts.push(param.name + " : " + param.ty.name())
    }
  }
  join_text(parts, ", ")
}

/// 格式化表达式。
pub fn format_expr(expr : Expr, opts : FormatOptions) -> String {
  match expr {
    Num(n) => n.to_string()
    BoolLit(b) => b.to_string()
    StringLit(text) => escaped_string(text)
    ArrayLit(items) => "[" + format_args(items, opts) + "]"
    Var(name) => name
    Binary(op, lhs, rhs) => {
      let left = format_expr(lhs, opts)
      let right = format_expr(rhs, opts)
      if opts.compact {
        left + op + right
      } else {
        "(" + left + " " + op + " " + right + ")"
      }
    }
    Compare(op, lhs, rhs) => {
      let left = format_expr(lhs, opts)
      let right = format_expr(rhs, opts)
      if opts.compact {
        left + op + right
      } else {
        "(" + left + " " + op + " " + right + ")"
      }
    }
    If(cond, then_e, else_e) => {
      let c = format_expr(cond, opts)
      let t = format_expr(then_e, opts)
      let e = format_expr(else_e, opts)
      "if " + c + " then " + t + " else " + e
    }
    Call(name, args) => name + "(" + format_args(args, opts) + ")"
    StructLit(name, fields) => {
      let parts : Array[String] = []
      for field in fields {
        parts.push(field.0 + ": " + format_expr(field.1, opts))
      }
      name + " { " + join_text(parts, ", ") + " }"
    }
    FieldAccess(obj, field) => format_expr(obj, opts) + "." + field
  }
}

/// 格式化单条语句。
pub fn format_stmt(stmt : Stmt, opts : FormatOptions, depth : Int) -> String {
  let pad = make_indent(depth * opts.indent)
  match stmt {
    Let(name, annotation, value) => {
      let prefix = if annotation == TypeAnn::unknown() {
        "let " + name
      } else {
        "let " + name + " : " + annotation.name()
      }
      pad + prefix + " = " + format_expr(value, opts)
    }
    ExprStmt(expr) => pad + format_expr(expr, opts)
    FunctionDefinition(name, type_params, params, return_type, body) => {
      let arrow = if return_type == TypeAnn::unknown() {
        ""
      } else {
        " -> " + return_type.name()
      }
      let generic = if type_params.length() > 0 {
        let parts : Array[String] = []
        for param in type_params {
          parts.push(param)
        }
        "[" + join_text(parts, ", ") + "]"
      } else {
        ""
      }
      pad + "fn " + name + generic + "(" + format_params(params) + ")" + arrow +
        " = " + format_expr(body, opts)
    }
    StructDefinition(name, fields) => {
      let parts : Array[String] = []
      for field in fields {
        if field.ty == TypeAnn::unknown() {
          parts.push(field.name)
        } else {
          parts.push(field.name + " : " + field.ty.name())
        }
      }
      pad + "struct " + name + " { " + join_text(parts, ", ") + " }"
    }
  }
}

/// 格式化整个程序。
pub fn format_program(stmts : Array[Stmt], opts : FormatOptions) -> String {
  let lines : Array[String] = []
  for stmt in stmts {
    lines.push(format_stmt(stmt, opts, 0))
  }
  let mut out = ""
  let mut i = 0
  while i < lines.length() {
    if i > 0 {
      out = out + ";\n"
    }
    out = out + lines[i]
    i += 1
  }
  out
}

/// 便捷入口：解析源码并格式化。
pub fn format_source(src : String, opts : FormatOptions) -> String {
  format_program(parse(src), opts)
}

/// 统计程序中的语句数。
pub fn stmt_count(stmts : Array[Stmt]) -> Int {
  stmts.length()
}

/// 统计程序中的 let 绑定数。
pub fn let_count(stmts : Array[Stmt]) -> Int {
  let mut count = 0
  for stmt in stmts {
    match stmt {
      Let(_, _, _) => count += 1
      ExprStmt(_) => ()
      FunctionDefinition(_, _, _, _, _) => ()
      StructDefinition(_, _) => ()
    }
  }
  count
}
