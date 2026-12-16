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

/// 从 token 序列中找到声明名位置：匹配 `keyword name` 模式（let/fn/struct）。
fn declaration_position(tokens : Array[Token], keyword : TokenKind, name : String) -> Int {
  let mut i = 0
  while i + 1 < tokens.length() {
    if tokens[i].kind == keyword && tokens[i + 1].kind == Ident && tokens[i + 1].text == name {
      return tokens[i + 1].position
    }
    i += 1
  }
  -1
}

/// 从 token 序列中找到字段声明位置（跟在 struct 名后的 `{` 内）。
fn field_position(tokens : Array[Token], struct_name : String, field : String) -> Int {
  let mut i = 0
  let mut in_struct = false
  while i < tokens.length() {
    if tokens[i].kind == KwStruct && i + 1 < tokens.length() && tokens[i + 1].text == struct_name {
      in_struct = true
      i += 2
      continue
    }
    if in_struct && tokens[i].kind == LBrace {
      i += 1
      continue
    }
    if in_struct && tokens[i].kind == RBrace {
      in_struct = false
      i += 1
      continue
    }
    if in_struct && tokens[i].kind == Ident && tokens[i].text == field {
      return tokens[i].position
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
        let position = declaration_position(tokens, KwLet, name)
        result.push(Symbol::new(name, Variable, annotation.name(), position))
      }
      FunctionDefinition(name, type_params, params, return_type, _) => {
        let position = declaration_position(tokens, KwFn, name)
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
        let position = declaration_position(tokens, KwStruct, name)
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
          let field_position = field_position(tokens, name, field.name)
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

/// 获取指定 struct 的字段符号（detail 形如 "StructName.field"）。
pub fn fields_of_struct(symbols : Array[Symbol], struct_name : String) -> Array[Symbol] {
  let result : Array[Symbol] = []
  let prefix = struct_name + "."
  for symbol in symbols {
    if symbol.kind.kind_name() == "field" && symbol.detail.has_prefix(prefix) {
      result.push(symbol)
    }
  }
  result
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

test "符号定位：未找到声明名或关键字不匹配时返回 -1" {
  let tokens = tokenize("let x = 1")
  assert_eq(declaration_position(tokens, KwFn, "x"), -1)
  assert_eq(declaration_position(tokens, KwLet, "missing"), -1)
}
