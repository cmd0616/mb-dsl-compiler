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
  session : ReplSession
  mut initialized : Bool
  mut shutdown : Bool
}

/// 创建 LSP 服务器。
pub fn LspServer::new() -> LspServer {
  {
    documents: Map([]),
    session: ReplSession::new(),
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
  let line = if location.line > 0 { location.line - 1 } else { 0 }
  let character = if location.column > 0 { location.column - 1 } else { 0 }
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
  let end_offset = diagnostic.position + 1
  let end = if end_offset <= source.length() {
    position_json(source, end_offset)
  } else {
    start
  }
  let fields : Map[String, Json] = {
    "range": Json::array([start, end]),
    "severity": Json::number(severity.to_double()),
    "code": Json::string(diagnostic.code),
    "source": Json::string("mb-dsl"),
    "message": Json::string(diagnostic.message),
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
  let capabilities : Map[String, Json] = {
    "hoverProvider": Json::boolean(true),
    "completionProvider": Json::object(completion_provider),
    "definitionProvider": Json::boolean(true),
    "textDocumentSync": Json::number(2.0),
  }
  let server_info : Map[String, Json] = {
    "name": Json::string("mb-dsl-compiler"),
    "version": Json::string("0.8.1"),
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
  let candidates = [
    "let", "fn", "struct", "module", "import", "pub",
    "if", "then", "else", "true", "false",
    "Int", "Bool", "String", "Array",
    "len", "first", "last",
  ]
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

/// 处理补全请求：静态候选 + 当前文档符号动态补全。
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
  let items = completion_items(prefix)
  for symbol in filter_symbols(extract_symbols(doc.text), prefix) {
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

/// 处理单个 LSP 请求，返回响应/通知消息列表与退出标记。
pub fn handle_request(server : LspServer, request : RpcRequest) -> LspOutcome {
  if request.is_notification {
    return handle_notification(server, request)
  }

  let response = match request.method_name {
    "initialize" => {
      server.initialized = true
      success_response(request.id, initialize_result())
    }
    "shutdown" => {
      server.shutdown = true
      success_response(request.id, Json::null())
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
    _ => error_response(request.id, RpcError::method_not_found("method not found"))
  }
  let messages : Array[String] = [response]
  LspOutcome::new(messages, false)
}
