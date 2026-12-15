// LSP 符号表：从源码 AST 提取声明位置，供 definition 与动态补全使用。
// 纯静态分析，不执行源码，避免副作用。

/// 符号类别。
pub enum SymbolKind {
  Variable
  Function
  Struct
  Field
}

/// 单个符号定义。
pub struct Symbol {
  name : String
  kind : SymbolKind
  detail : String
  position : Int
}

/// 创建符号。
pub fn Symbol::new(name : String, kind : SymbolKind, detail : String, position : Int) -> Symbol {
  { name: name, kind: kind, detail: detail, position: position }
}

/// 符号名。
pub fn Symbol::symbol_name(self : Symbol) -> String {
  self.name
}

/// 符号类别。
pub fn Symbol::symbol_kind(self : Symbol) -> SymbolKind {
  self.kind
}

/// 符号详情。
pub fn Symbol::symbol_detail(self : Symbol) -> String {
  self.detail
}

/// 符号位置（源码偏移）。
pub fn Symbol::symbol_position(self : Symbol) -> Int {
  self.position
}

/// 符号类别名称。
pub fn SymbolKind::kind_name(self : SymbolKind) -> String {
  match self {
    Variable => "variable"
    Function => "function"
    Struct => "struct"
    Field => "field"
  }
}

/// 符号类别对应的 LSP CompletionItem.kind 数值。
pub fn SymbolKind::completion_kind(self : SymbolKind) -> Int {
  match self {
    Variable => 6
    Function => 3
    Struct => 23
    Field => 5
  }
}

/// 从 token 序列中找到指定声明名的位置（源码偏移）。
fn declaration_position(tokens : Array[Token], name : String, from : Int) -> Int {
  let mut seen = 0
  let mut i = 0
  while i < tokens.length() {
    let token = tokens[i]
    if token.kind == Ident && token.text == name {
      if seen == from {
        return token.position
      }
      seen += 1
    }
    i += 1
  }
  -1
}

/// 从源码提取符号表。
pub fn extract_symbols(source : String) -> Array[Symbol] {
  let result : Array[Symbol] = []
  let stmts = parse(source)
  let tokens = tokenize(source)
  for stmt in stmts {
    match stmt {
      Let(name, annotation, _) => {
        let position = declaration_position(tokens, name, 0)
        result.push(Symbol::new(name, Variable, annotation.name(), position))
      }
      FunctionDefinition(name, type_params, params, return_type, _) => {
        let position = declaration_position(tokens, name, 0)
        let mut detail = "fn("
        let mut i = 0
        while i < params.length() {
          if i > 0 {
            detail = detail + ", "
          }
          detail = detail + params[i].name + " : " + params[i].ty.name()
          i += 1
        }
        detail = detail + ")"
        if return_type != TypeAnn::unknown() {
          detail = detail + " -> " + return_type.name()
        }
        if type_params.length() > 0 {
          detail = "<" + name + "[" + type_params.join(", ") + "] " + detail + ">"
        } else {
          detail = "<" + name + " " + detail + ">"
        }
        result.push(Symbol::new(name, Function, detail, position))
      }
      StructDefinition(name, fields) => {
        let position = declaration_position(tokens, name, 0)
        let mut detail = "struct " + name + " { "
        let mut i = 0
        while i < fields.length() {
          if i > 0 {
            detail = detail + ", "
          }
          detail = detail + fields[i].name + " : " + fields[i].ty.name()
          i += 1
        }
        detail = detail + " }"
        result.push(Symbol::new(name, Struct, detail, position))
        for field in fields {
          let field_position = declaration_position(tokens, field.name, 0)
          result.push(Symbol::new(field.name, Field, name + "." + field.name, field_position))
        }
      }
      ExprStmt(_) => ()
    }
  }
  result
}

/// 查找符号定义（按名称精确匹配）。
pub fn find_symbol(symbols : Array[Symbol], name : String) -> Symbol? {
  for symbol in symbols {
    if symbol.name == name && symbol.position >= 0 {
      return Some(symbol)
    }
  }
  None
}

/// 按名称前缀筛选符号（用于补全）。
pub fn filter_symbols(symbols : Array[Symbol], prefix : String) -> Array[Symbol] {
  let result : Array[Symbol] = []
  for symbol in symbols {
    if symbol.name.has_prefix(prefix) {
      result.push(symbol)
    }
  }
  result
}
