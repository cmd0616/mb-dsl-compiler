// LSP 服务器核心：生命周期、文档管理、诊断、hover、补全。
// 纯逻辑，与 IO 解耦；输入输出均为 JSON-RPC 消息字符串，便于测试。

/// LSP 文本文档。
pub struct LspDocument {
  uri : String
  text : String
  version : Int
}

/// 创建文档。
pub fn LspDocument::new(uri : String, text : String, version : Int) -> LspDocument {
  { uri: uri, text: text, version: version }
}

/// LSP 服务器状态。
pub struct LspServer {
  documents : Map[String, LspDocument]
  mut initialized : Bool
  mut shutdown : Bool
}

/// 创建 LSP 服务器。
pub fn LspServer::new() -> LspServer {
  {
    documents: Map([]),
    initialized: false,
    shutdown: false,
  }
}

/// 服务器是否已初始化。
pub fn LspServer::is_initialized(self : LspServer) -> Bool {
  self.initialized
}

/// 服务器是否收到 shutdown。
pub fn LspServer::is_shutdown(self : LspServer) -> Bool {
  self.shutdown
}

/// 已打开文档数量。
pub fn LspServer::document_count(self : LspServer) -> Int {
  self.documents.length()
}

/// 处理 LSP 消息的结果。
pub struct LspOutcome {
  messages : Array[String]
  should_exit : Bool
}

/// 创建处理结果。
pub fn LspOutcome::new(messages : Array[String], should_exit : Bool) -> LspOutcome {
  { messages: messages, should_exit: should_exit }
}

/// 将 LSP 的 0-based 行列转为源码字符偏移。
pub fn position_to_offset(source : String, line : Int, character : Int) -> Int {
  let mut current_line = 0
  let mut current_col = 0
  let mut offset = 0
  let mut i = 0
  while i < source.length() {
    if current_line == line && current_col == character {
      return offset
    }
    let c = source[i]
    if c == '\n' {
      if current_line == line {
        return offset
      }
      current_line += 1
      current_col = 0
    } else {
      current_col += 1
    }
    offset += 1
    i += 1
  }
  offset
}

/// 构建 LSP Position JSON（0-based）。
fn position_json(source : String, offset : Int) -> Json {
  let location = location_at(source, offset)
  let line = zero_based(location.line)
  let character = zero_based(location.column)
  let fields : Map[String, Json] = {
    "line": Json::number(line.to_double()),
    "character": Json::number(character.to_double()),
  }
  Json::object(fields)
}

/// 构建单个诊断 JSON。
fn diagnostic_json(source : String, diagnostic : Diagnostic) -> Json {
  let severity = match diagnostic.severity {
    Error => 1
    Warning => 2
    Info => 3
  }
  let start = position_json(source, diagnostic.position)
  let mut end_offset = diagnostic.position + 1
  for token in tokenize(source) {
    if token.position == diagnostic.position && token.text.length() > 0 {
      end_offset = diagnostic.position + token.text.length()
      break
    }
  }
  let end = if end_offset <= source.length() {
    position_json(source, end_offset)
  } else {
    start
  }
  let diagnostic_range : Map[String, Json] = {
    "start": start,
    "end": end,
  }
  let fields : Map[String, Json] = {
    "range": Json::object(diagnostic_range),
    "severity": Json::number(severity.to_double()),
    "code": Json::string(diagnostic.code),
    "source": Json::string("mb-dsl"),
    "message": Json::string(diagnostic.message),
  }
  let code = DiagnosticCode::from_text(diagnostic.code)
  let symbol = code.suggested_symbol(diagnostic.message)
  if symbol.length() > 0 {
    let data : Map[String, Json] = { "suggestedSymbol": Json::string(symbol) }
    fields["data"] = Json::object(data)
  }
  Json::object(fields)
}

/// 为文档生成 publishDiagnostics 通知。
pub fn publish_diagnostics(uri : String, source : String) -> String {
  let bag = lint(source)
  let diagnostics : Array[Json] = []
  let mut i = 0
  while i < bag.len() {
    diagnostics.push(diagnostic_json(source, bag.at(i)))
    i += 1
  }
  let params : Map[String, Json] = {
    "uri": Json::string(uri),
    "diagnostics": Json::array(diagnostics),
  }
  notification_message("textDocument/publishDiagnostics", Json::object(params))
}

/// 将 SourceMap 的 1-based 位置安全转换为 LSP 的 0-based 位置。
fn zero_based(value : Int) -> Int {
  if value > 0 { value - 1 } else { 0 }
}

/// 从对象字段取子对象（先解包 Json?）。
fn object_field(obj : Map[String, Json], key : String) -> Map[String, Json]? {
  match obj.get(key) {
    Some(value) => json_object(value)
    None => None
  }
}

/// 构建 initialize 响应。
fn initialize_result() -> Json {
  let completion_provider : Map[String, Json] = {
    "triggerCharacters": Json::array([Json::string(".")]),
  }
  let token_types : Array[Json] = [
    Json::string("keyword"), Json::string("variable"), Json::string("function"),
    Json::string("type"), Json::string("number"), Json::string("string"),
    Json::string("operator"), Json::string("property"),
  ]
  let legend : Map[String, Json] = {
    "tokenTypes": Json::array(token_types),
    "tokenModifiers": Json::array([]),
  }
  let semantic_provider : Map[String, Json] = {
    "legend": Json::object(legend),
    "full": Json::boolean(true),
  }
  let signature_provider : Map[String, Json] = {
    "triggerCharacters": Json::array([Json::string("("), Json::string(",")]),
  }
  let capabilities : Map[String, Json] = {
    "hoverProvider": Json::boolean(true),
    "completionProvider": Json::object(completion_provider),
    "definitionProvider": Json::boolean(true),
    "semanticTokensProvider": Json::object(semantic_provider),
    "signatureHelpProvider": Json::object(signature_provider),
    "codeActionProvider": Json::boolean(true),
    "textDocumentSync": Json::number(2.0),
  }
  let server_info : Map[String, Json] = {
    "name": Json::string(product_name()),
    "version": Json::string(product_version()),
  }
  let fields : Map[String, Json] = {
    "capabilities": Json::object(capabilities),
    "serverInfo": Json::object(server_info),
  }
  Json::object(fields)
}

/// hover 辅助：找到光标所在 token，返回其类型描述。
pub fn hover_at(source : String, line : Int, character : Int) -> String {
  let offset = position_to_offset(source, line, character)
  let tokens = tokenize(source)
  let mut best = ""
  let mut best_distance = 1000000
  for token in tokens {
    if token.kind == Eof {
      continue
    }
    let start = token.position
    let end = start + token.text.length()
    if start <= offset && offset <= end {
      let distance = offset - start
      if distance < best_distance {
        best_distance = distance
        best = token.text
      }
    }
  }
  if best.length() == 0 {
    return ""
  }
  let session = ReplSession::new()
  let _ = session.eval(source)
  let typing = session.type_of_source(best)
  if typing != "Unknown" && typing != "Statement" && typing.length() > 0 {
    return typing
  }
  match best {
    "Int" => "Int"
    "Bool" => "Bool"
    "String" => "String"
    "Array" => "Array"
    "let" => "keyword let"
    "fn" => "keyword fn"
    "struct" => "keyword struct"
    "module" => "keyword module"
    "import" => "keyword import"
    "pub" => "keyword pub"
    _ => best
  }
}

/// 获取补全候选。
fn completion_items(prefix : String) -> Array[Json] {
  let candidates : Array[String] = [
    "let", "fn", "struct", "module", "import", "pub",
    "if", "then", "else", "true", "false",
    "Int", "Bool", "String", "Array",
  ]
  let builtins = BuiltinTable::new()
  let mut builtin_index = 0
  while builtin_index < builtins.count() {
    candidates.push(builtins.at(builtin_index))
    builtin_index += 1
  }
  let result : Array[Json] = []
  for name in candidates {
    if name.has_prefix(prefix) {
      let fields : Map[String, Json] = {
        "label": Json::string(name),
        "kind": Json::number(14.0),
      }
      result.push(Json::object(fields))
    }
  }
  result
}

/// 从 didChange 的 contentChanges 提取文本。
fn request_changes(params : Map[String, Json]) -> Array[String] {
  let result : Array[String] = []
  match params.get("contentChanges") {
    Some(Array(changes)) => {
      for change in changes {
        match json_object(change) {
          Some(change_obj) => {
            match json_string(change_obj, "text") {
              Some(text) => result.push(text)
              None => ()
            }
          }
          None => ()
        }
      }
    }
    _ => ()
  }
  result
}

/// 处理 didOpen。
fn handle_did_open(server : LspServer, params : Json, messages : Array[String]) -> Unit {
  match json_object(params) {
    Some(obj) => {
      match object_field(obj, "textDocument") {
        Some(doc_obj) => {
          let uri = json_string(doc_obj, "uri")
          let text = json_string(doc_obj, "text")
          let version = json_int(doc_obj, "version")
          match (uri, text, version) {
            (Some(uri_value), Some(text_value), Some(version_value)) => {
              server.documents[uri_value] = LspDocument::new(uri_value, text_value, version_value)
              messages.push(publish_diagnostics(uri_value, text_value))
            }
            _ => ()
          }
        }
        None => ()
      }
    }
    None => ()
  }
}

/// 处理 didChange。
fn handle_did_change(server : LspServer, params : Json, messages : Array[String]) -> Unit {
  match json_object(params) {
    Some(obj) => {
      match object_field(obj, "textDocument") {
        Some(doc_obj) => {
          let uri = json_string(doc_obj, "uri")
          let version = json_int(doc_obj, "version")
          let changes = request_changes(obj)
          match (uri, version) {
            (Some(uri_value), Some(version_value)) => {
              if changes.length() > 0 {
                let text = changes[changes.length() - 1]
                server.documents[uri_value] = LspDocument::new(uri_value, text, version_value)
                messages.push(publish_diagnostics(uri_value, text))
              }
            }
            _ => ()
          }
        }
        None => ()
      }
    }
    None => ()
  }
}

/// 处理 didClose。
fn handle_did_close(server : LspServer, params : Json, messages : Array[String]) -> Unit {
  match json_object(params) {
    Some(obj) => {
      match object_field(obj, "textDocument") {
        Some(doc_obj) => {
          match json_string(doc_obj, "uri") {
            Some(uri) => {
              server.documents.remove(uri)
              let empty : Array[Json] = []
              let diag_params : Map[String, Json] = {
                "uri": Json::string(uri),
                "diagnostics": Json::array(empty),
              }
              messages.push(
                notification_message("textDocument/publishDiagnostics", Json::object(diag_params)),
              )
            }
            None => ()
          }
        }
        None => ()
      }
    }
    None => ()
  }
}

/// 处理通知类消息。
fn handle_notification(server : LspServer, request : RpcRequest) -> LspOutcome {
  let messages : Array[String] = []
  let mut should_exit = false
  match request.method_name {
    "initialized" => ()
    "exit" => should_exit = true
    "textDocument/didOpen" => handle_did_open(server, request.params, messages)
    "textDocument/didChange" => handle_did_change(server, request.params, messages)
    "textDocument/didClose" => handle_did_close(server, request.params, messages)
    _ => ()
  }
  LspOutcome::new(messages, should_exit)
}

/// 从请求参数中查找文档。
fn document_from_params(server : LspServer, params : Json) -> LspDocument? {
  let obj = match json_object(params) {
    Some(value) => value
    None => return None
  }
  let text_doc = match object_field(obj, "textDocument") {
    Some(value) => value
    None => return None
  }
  let uri = match json_string(text_doc, "uri") {
    Some(value) => value
    None => return None
  }
  server.documents.get(uri)
}

/// 从位置参数中读取行列。
fn position_from_params(params : Json) -> (Int, Int)? {
  let obj = match json_object(params) {
    Some(value) => value
    None => return None
  }
  let position = match object_field(obj, "position") {
    Some(value) => value
    None => return None
  }
  let line = match json_int(position, "line") {
    Some(value) => value
    None => return None
  }
  let character = match json_int(position, "character") {
    Some(value) => value
    None => return None
  }
  Some((line, character))
}

/// 处理 hover 请求。
fn handle_hover(server : LspServer, params : Json) -> Json? {
  let doc = match document_from_params(server, params) {
    Some(value) => value
    None => return None
  }
  let position = match position_from_params(params) {
    Some(value) => value
    None => return None
  }
  let type_name = hover_at(doc.text, position.0, position.1)
  if type_name.length() == 0 {
    return None
  }
  let contents : Map[String, Json] = {
    "kind": Json::string("markdown"),
    "value": Json::string("`" + type_name + "`"),
  }
  let result : Map[String, Json] = { "contents": Json::object(contents) }
  Some(Json::object(result))
}

/// 把符号转为 LSP CompletionItem JSON。
fn symbol_completion_json(symbol : Symbol) -> Json {
  let fields : Map[String, Json] = {
    "label": Json::string(symbol.name),
    "kind": Json::number(symbol.kind.completion_kind().to_double()),
    "detail": Json::string(symbol.detail),
  }
  Json::object(fields)
}

/// 若光标处为字段访问（x.），返回接收者的 struct 名字；否则返回 ""。
fn field_receiver(source : String, offset : Int) -> String {
  if offset <= 0 || source[offset - 1] != '.' {
    return ""
  }
  let mut end = offset - 1
  while end > 0 {
    let c = source[end - 1]
    if c == ' ' || c == '\n' || c == '\t' || c == ';' || c == '(' || c == ')' ||
       c == ',' || c == '.' || c == '{' || c == '}' || c == '[' || c == ']' || c == ':' || c == '=' {
      break
    }
    end -= 1
  }
  source[end:offset - 1].to_owned()
}

/// 处理补全请求：字段访问时仅补字段，否则静态候选 + 文档符号。
fn handle_completion(server : LspServer, params : Json) -> Json {
  let empty : Array[Json] = []
  let doc = match document_from_params(server, params) {
    Some(value) => value
    None => return Json::array(empty)
  }
  let position = match position_from_params(params) {
    Some(value) => value
    None => return Json::array(empty)
  }
  let offset = position_to_offset(doc.text, position.0, position.1)
  let mut start = offset
  while start > 0 {
    let c = doc.text[start - 1]
    if c == ' ' || c == '\n' || c == '\t' || c == ';' || c == '(' || c == ',' || c == '.' {
      break
    }
    start -= 1
  }
  let prefix = doc.text[start:offset].to_owned()
  let symbols = extract_symbols(doc.text)
  let receiver = field_receiver(doc.text, offset)
  if receiver.length() > 0 {
    let session = ReplSession::new()
    let _ = session.eval(doc.text)
    let receiver_type = session.type_of_source(receiver)
    let fields = fields_of_struct(symbols, receiver_type)
    if fields.length() > 0 {
      let field_items : Array[Json] = []
      for field in filter_symbols(fields, prefix) {
        field_items.push(symbol_completion_json(field))
      }
      return Json::array(field_items)
    }
  }
  let items = completion_items(prefix)
  for symbol in filter_symbols(symbols, prefix) {
    items.push(symbol_completion_json(symbol))
  }
  Json::array(items)
}

/// 提取光标所在的标识符文本。
fn word_at(source : String, line : Int, character : Int) -> String {
  let offset = position_to_offset(source, line, character)
  let mut start = offset
  while start > 0 {
    let c = source[start - 1]
    if c == ' ' || c == '\n' || c == '\t' || c == ';' || c == '(' || c == ')' ||
       c == ',' || c == '.' || c == '{' || c == '}' || c == '[' || c == ']' || c == ':' || c == '=' {
      break
    }
    start -= 1
  }
  let mut end = offset
  while end < source.length() {
    let c = source[end]
    if c == ' ' || c == '\n' || c == '\t' || c == ';' || c == '(' || c == ')' ||
       c == ',' || c == '.' || c == '{' || c == '}' || c == '[' || c == ']' || c == ':' || c == '=' {
      break
    }
    end += 1
  }
  source[start:end].to_owned()
}

/// 处理定义跳转请求：在当前文档符号表中查找光标标识符的声明位置。
fn handle_definition(server : LspServer, params : Json) -> Json? {
  let doc = match document_from_params(server, params) {
    Some(value) => value
    None => return None
  }
  let position = match position_from_params(params) {
    Some(value) => value
    None => return None
  }
  let word = word_at(doc.text, position.0, position.1)
  if word.length() == 0 {
    return None
  }
  let symbol = match find_symbol(extract_symbols(doc.text), word) {
    Some(value) => value
    None => return None
  }
  let location = location_at(doc.text, symbol.position)
  let start : Map[String, Json] = {
    "line": Json::number((location.line - 1).to_double()),
    "character": Json::number((location.column - 1).to_double()),
  }
  let end : Map[String, Json] = {
    "line": Json::number((location.line - 1).to_double()),
    "character": Json::number((location.column - 1 + word.length()).to_double()),
  }
  let range : Map[String, Json] = { "start": Json::object(start), "end": Json::object(end) }
  let result : Map[String, Json] = {
    "uri": Json::string(doc.uri),
    "range": Json::object(range),
  }
  Some(Json::object(result))
}

/// 词法 token 对应的 semantic token 类型索引；-1 表示不发送。
fn semantic_token_type(kind : TokenKind, prev : TokenKind, next : TokenKind, text : String) -> Int {
  match kind {
    Number => 4
    Str => 5
    KwLet | KwIf | KwThen | KwElse | KwFn | KwModule | KwImport | KwPub | KwStruct | KwTrue | KwFalse => 0
    Plus | Minus | Star | Slash | Assign | Greater | Less | Arrow => 6
    Ident => {
      if prev == Dot {
        7
      } else if next == LParen {
        2
      } else if text.length() > 0 && text[0] >= 'A' && text[0] <= 'Z' {
        3
      } else {
        1
      }
    }
    _ => -1
  }
}

/// 生成 textDocument/semanticTokens/full 结果。
pub fn semantic_tokens_full(source : String) -> Json {
  let tokens = tokenize(source)
  let data : Array[Json] = []
  let mut prev_line = 0
  let mut prev_start = 0
  let mut i = 0
  while i < tokens.length() {
    let token = tokens[i]
    let prev_kind = if i > 0 { tokens[i - 1].kind } else { Eof }
    let next_kind = if i + 1 < tokens.length() { tokens[i + 1].kind } else { Eof }
    let type_index = semantic_token_type(token.kind, prev_kind, next_kind, token.text)
    if type_index >= 0 {
      let loc = location_at(source, token.position)
      let line = zero_based(loc.line)
      let col = zero_based(loc.column)
      let delta_line = line - prev_line
      let delta_start = if delta_line == 0 { col - prev_start } else { col }
      data.push(Json::number(delta_line.to_double()))
      data.push(Json::number(delta_start.to_double()))
      data.push(Json::number(token.text.length().to_double()))
      data.push(Json::number(type_index.to_double()))
      data.push(Json::number(0.0))
      prev_line = line
      prev_start = col
    }
    i += 1
  }
  let fields : Map[String, Json] = { "data": Json::array(data) }
  Json::object(fields)
}

fn is_ident_char(c : UInt16) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
  (c >= '0' && c <= '9') || c == '_'
}

/// 从光标向左定位最近的未闭合调用括号，返回函数名与当前参数序号。
fn call_context(source : String, offset : Int) -> (String, Int)? {
  let mut i = offset - 1
  let mut depth = 0
  let mut commas = 0
  while i >= 0 {
    let c = source[i]
    if c == ')' {
      depth += 1
    } else if c == '(' {
      if depth == 0 {
        let mut start = i
        while start > 0 && is_ident_char(source[start - 1]) {
          start -= 1
        }
        let name = source[start:i].to_owned()
        if name.length() > 0 {
          return Some((name, commas))
        }
        return None
      }
      depth -= 1
    } else if c == ',' && depth == 0 {
      commas += 1
    }
    i -= 1
  }
  None
}

fn signature_from_stmts(stmts : Array[Stmt], name : String) -> (String, Array[Json])? {
  for stmt in stmts {
    match stmt {
      FunctionDefinition(fn_name, _, params, ret, _) => {
        if fn_name == name {
          let labels : Array[Json] = []
          let mut label = name + "("
          let mut i = 0
          for param in params {
            if i > 0 {
              label = label + ", "
            }
            let part = param.name + ": " + param.ty.name()
            label = label + part
            let p : Map[String, Json] = { "label": Json::string(part) }
            labels.push(Json::object(p))
            i += 1
          }
          label = label + ")"
          if !ret.is_unknown() {
            label = label + " -> " + ret.name()
          }
          return Some((label, labels))
        }
      }
      _ => ()
    }
  }
  None
}

fn signature_from_builtin(name : String) -> (String, Array[Json])? {
  let arity = builtin_arity(name)
  if arity < 0 {
    return None
  }
  let labels : Array[Json] = []
  let mut label = name + "("
  let mut i = 0
  while i < arity {
    if i > 0 {
      label = label + ", "
    }
    let part = "arg" + i.to_string()
    label = label + part
    let p : Map[String, Json] = { "label": Json::string(part) }
    labels.push(Json::object(p))
    i += 1
  }
  Some((label + ")", labels))
}

/// 生成 textDocument/signatureHelp 结果。
pub fn signature_help(source : String, line : Int, character : Int) -> Json? {
  let offset = position_to_offset(source, line, character)
  match call_context(source, offset) {
    None => None
    Some(context) => {
      let parsed = parse_tokens_with_diagnostics(tokenize(source))
      let signature = match signature_from_stmts(parsed.stmts, context.0) {
        Some(value) => Some(value)
        None => signature_from_builtin(context.0)
      }
      match signature {
        None => None
        Some((label, params)) => {
          if params.length() == 0 {
            return None
          }
          let active = if context.1 < params.length() { context.1 } else { params.length() - 1 }
          let sig : Map[String, Json] = {
            "label": Json::string(label),
            "parameters": Json::array(params),
            "activeParameter": Json::number(active.to_double()),
          }
          let result : Map[String, Json] = {
            "signatures": Json::array([Json::object(sig)]),
            "activeSignature": Json::number(0.0),
            "activeParameter": Json::number(active.to_double()),
          }
          Some(Json::object(result))
        }
      }
    }
  }
}

fn single_edit_action(title : String, uri : String, range : Map[String, Json], new_text : String, diagnostic : Json) -> Json {
  let item : Map[String, Json] = {
    "range": Json::object(range),
    "newText": Json::string(new_text),
  }
  let changes : Map[String, Json] = Map([])
  changes[uri] = Json::array([Json::object(item)])
  let edit : Map[String, Json] = { "changes": Json::object(changes) }
  let fields : Map[String, Json] = {
    "title": Json::string(title),
    "kind": Json::string("quickfix"),
    "diagnostics": Json::array([diagnostic]),
    "edit": Json::object(edit),
  }
  Json::object(fields)
}

fn action_for_diagnostic(uri : String, item : Json) -> Json? {
  let d = match json_object(item) {
    Some(value) => value
    None => return None
  }
  let code = match json_string(d, "code") {
    Some(value) => value
    None => return None
  }
  let message = match json_string(d, "message") {
    Some(value) => value
    None => return None
  }
  let range = match object_field(d, "range") {
    Some(value) => value
    None => return None
  }
  let diagnostic_code = DiagnosticCode::from_text(code)
  let structured_name = match object_field(d, "data") {
    Some(data) => match json_string(data, "suggestedSymbol") {
      Some(value) => value
      None => ""
    }
    None => ""
  }
  let name = if structured_name.length() > 0 {
    structured_name
  } else {
    diagnostic_code.suggested_symbol(message)
  }
  if diagnostic_code == DiagnosticCode::undefined_variable() {
    if name.length() > 0 {
      return Some(single_edit_action("Declare variable '" + name + "'", uri, range, "let " + name + " = 0; ", item))
    }
  } else if diagnostic_code == DiagnosticCode::unknown_function() {
    if name.length() > 0 {
      return Some(single_edit_action("Define function '" + name + "'", uri, range, "fn " + name + "() = 0; ", item))
    }
  } else if diagnostic_code == DiagnosticCode::zero_literal() {
    return Some(single_edit_action("Replace zero literal with 1", uri, range, "1", item))
  }
  None
}

/// 生成 textDocument/codeAction 结果。
pub fn code_actions(uri : String, params : Json) -> Json {
  let actions : Array[Json] = []
  let obj = match json_object(params) {
    Some(value) => value
    None => return Json::array(actions)
  }
  let context = match object_field(obj, "context") {
    Some(value) => value
    None => return Json::array(actions)
  }
  let diagnostics = match context.get("diagnostics") {
    Some(Array(items)) => items
    _ => return Json::array(actions)
  }
  for item in diagnostics {
    match action_for_diagnostic(uri, item) {
      Some(action) => actions.push(action)
      None => ()
    }
  }
  Json::array(actions)
}

/// 处理单个 LSP 请求，返回响应/通知消息列表与退出标记。
pub fn handle_request(server : LspServer, request : RpcRequest) -> LspOutcome {
  if request.is_notification {
    return handle_notification(server, request)
  }
  let empty_actions : Array[Json] = []

  let response = match request.method_name {
    "initialize" => {
      if server.initialized {
        error_response(request.id, RpcError::invalid_request("server already initialized"))
      } else {
        server.initialized = true
        success_response(request.id, initialize_result())
      }
    }
    "shutdown" => {
      if !server.initialized || server.shutdown {
        error_response(request.id, RpcError::invalid_request("server cannot be shut down in current state"))
      } else {
        server.shutdown = true
        success_response(request.id, Json::null())
      }
    }
    _ if !server.initialized || server.shutdown => {
      error_response(request.id, RpcError::invalid_request("server is not initialized or already shutdown"))
    }
    "textDocument/hover" => {
      match handle_hover(server, request.params) {
        Some(result) => success_response(request.id, result)
        None => success_response(request.id, Json::null())
      }
    }
    "textDocument/completion" => success_response(request.id, handle_completion(server, request.params))
    "textDocument/definition" => {
      match handle_definition(server, request.params) {
        Some(result) => success_response(request.id, result)
        None => success_response(request.id, Json::null())
      }
    }
    "textDocument/semanticTokens/full" => {
      match document_from_params(server, request.params) {
        Some(doc) => success_response(request.id, semantic_tokens_full(doc.text))
        None => error_response(request.id, RpcError::invalid_params("document not found"))
      }
    }
    "textDocument/signatureHelp" => {
      match (document_from_params(server, request.params), position_from_params(request.params)) {
        (Some(doc), Some(position)) => {
          match signature_help(doc.text, position.0, position.1) {
            Some(result) => success_response(request.id, result)
            None => success_response(request.id, Json::null())
          }
        }
        _ => error_response(request.id, RpcError::invalid_params("document and position required"))
      }
    }
    "textDocument/codeAction" => {
      match document_from_params(server, request.params) {
        Some(doc) => success_response(request.id, code_actions(doc.uri, request.params))
        None => success_response(request.id, Json::array(empty_actions))
      }
    }
    _ => error_response(request.id, RpcError::method_not_found("method not found"))
  }
  let messages : Array[String] = [response]
  LspOutcome::new(messages, false)
}
