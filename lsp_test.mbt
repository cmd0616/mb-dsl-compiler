// LSP 测试：JSON-RPC 协议、帧解析、服务器生命周期、诊断、hover、补全与文档同步。

fn ready_server() -> @mb-dsl-compiler.LspServer {
  let server = @mb-dsl-compiler.LspServer::new()
  let _ = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(0), "initialize", Json::empty_object()),
  )
  server
}

test "LSP：请求 ID 的 JSON 往返" {
  let num = @mb-dsl-compiler.RequestId::number(7)
  match num.to_json() {
    Number(value, ..) => assert_eq(value.to_int(), 7)
    _ => assert_eq(false, true)
  }
  let text = @mb-dsl-compiler.RequestId::text("abc")
  match text.to_json() {
    String(value) => assert_eq(value, "abc")
    _ => assert_eq(false, true)
  }
  match @mb-dsl-compiler.RequestId::no_id().to_json() {
    Null => assert_eq(true, true)
    _ => assert_eq(false, true)
  }
  match @mb-dsl-compiler.RequestId::null().to_json() {
    Null => assert_eq(true, true)
    _ => assert_eq(false, true)
  }
}

test "LSP：显式 null ID 与非法 ID 处理" {
  match @mb-dsl-compiler.parse_request("{\"jsonrpc\":\"2.0\",\"id\":null,\"method\":\"shutdown\",\"params\":{}}") {
    Ok(request) => {
      assert_eq(request.is_notification, false)
      match request.id {
        Null => assert_eq(true, true)
        _ => assert_eq(false, true)
      }
    }
    Err(_) => assert_eq(false, true)
  }
  match @mb-dsl-compiler.parse_request("{\"jsonrpc\":\"2.0\",\"id\":true,\"method\":\"shutdown\"}") {
    Ok(_) => assert_eq(false, true)
    Err(error) => assert_eq(error.code, -32600)
  }
}

test "LSP：生命周期状态机拒绝非法阶段请求" {
  let server = @mb-dsl-compiler.LspServer::new()
  let early = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(1), "textDocument/hover", Json::empty_object()),
  )
  assert_eq(early.messages[0].contains("-32600"), true)

  let _ = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(2), "initialize", Json::empty_object()),
  )
  let repeated = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(3), "initialize", Json::empty_object()),
  )
  assert_eq(repeated.messages[0].contains("-32600"), true)

  let _ = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(4), "shutdown", Json::empty_object()),
  )
  let after = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(5), "textDocument/hover", Json::empty_object()),
  )
  assert_eq(after.messages[0].contains("-32600"), true)
}

test "LSP：请求解析" {
  match @mb-dsl-compiler.parse_request("{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\",\"params\":{}}") {
    Ok(request) => {
      assert_eq(request.method_name, "initialize")
      assert_eq(request.is_notification, false)
      match request.id {
        Num(value) => assert_eq(value, 1)
        _ => assert_eq(false, true)
      }
    }
    Err(_) => assert_eq(false, true)
  }
  match @mb-dsl-compiler.parse_request("{\"jsonrpc\":\"2.0\",\"method\":\"exit\"}") {
    Ok(request) => {
      assert_eq(request.method_name, "exit")
      assert_eq(request.is_notification, true)
    }
    Err(_) => assert_eq(false, true)
  }
  match @mb-dsl-compiler.parse_request("not json") {
    Ok(_) => assert_eq(false, true)
    Err(error) => assert_eq(error.code, -32700)
  }
  match @mb-dsl-compiler.parse_request("{\"jsonrpc\":\"1.0\",\"id\":1,\"method\":\"x\"}") {
    Ok(_) => assert_eq(false, true)
    Err(error) => assert_eq(error.code, -32600)
  }
}

test "LSP：帧解析" {
  let body1 = "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\"}"
  let body2 = "{\"jsonrpc\":\"2.0\",\"method\":\"exit\"}"
  let stream = "Content-Length: " + body1.length().to_string() + "\r\n\r\n" + body1 +
    "Content-Length: " + body2.length().to_string() + "\n\n" + body2
  let frames = @mb-dsl-compiler.parse_frames(stream)
  assert_eq(frames.length(), 2)
  assert_eq(frames[0], body1)
  assert_eq(frames[1], body2)
  assert_eq(@mb-dsl-compiler.parse_frames("").length(), 0)
  assert_eq(@mb-dsl-compiler.parse_frames("Content-Length: 5\r\n\r\nabc").length(), 0)
}

test "LSP：UTF-8 字节长度与帧解析" {
  assert_eq(@mb-dsl-compiler.utf8_byte_length("abc"), 3)
  assert_eq(@mb-dsl-compiler.utf8_byte_length("你好"), 6)
  assert_eq(@mb-dsl-compiler.utf8_byte_length("a你b"), 5)

  let body = "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"echo\",\"msg\":\"你好\"}"
  let stream = "Content-Length: " + @mb-dsl-compiler.utf8_byte_length(body).to_string() + "\r\n\r\n" + body
  let frames = @mb-dsl-compiler.parse_frames(stream)
  assert_eq(frames.length(), 1)
  assert_eq(frames[0], body)
}

test "LSP：响应与通知构造" {
  let response = @mb-dsl-compiler.success_response(@mb-dsl-compiler.RequestId::number(1), Json::string("ok"))
  assert_eq(response.contains("\"id\":1"), true)
  assert_eq(response.contains("\"result\":\"ok\""), true)
  let error = @mb-dsl-compiler.error_response(@mb-dsl-compiler.RequestId::number(2), @mb-dsl-compiler.RpcError::method_not_found("nope"))
  assert_eq(error.contains("-32601"), true)
  let note = @mb-dsl-compiler.notification_message("test", Json::object({ "x": Json::number(1.0) }))
  assert_eq(note.contains("\"method\":\"test\""), true)
}

test "LSP：服务器初始化与关闭" {
  let server = @mb-dsl-compiler.LspServer::new()
  assert_eq(server.is_initialized(), false)
  assert_eq(server.document_count(), 0)
  let init_request = @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(1), "initialize", Json::empty_object())
  let init = @mb-dsl-compiler.handle_request(server, init_request)
  assert_eq(init.messages.length(), 1)
  assert_eq(init.messages[0].contains("hoverProvider"), true)
  assert_eq(server.is_initialized(), true)

  let shutdown = @mb-dsl-compiler.handle_request(server, @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(2), "shutdown", Json::empty_object()))
  assert_eq(shutdown.messages[0].contains("\"result\":null"), true)
  assert_eq(server.is_shutdown(), true)

  let exit_request = @mb-dsl-compiler.RpcRequest::notification("exit", Json::empty_object())
  let exit = @mb-dsl-compiler.handle_request(server, exit_request)
  assert_eq(exit.should_exit, true)
}

test "LSP：诊断 range 使用标准 start/end 对象" {
  let message = @mb-dsl-compiler.publish_diagnostics("file:///diag.dsl", "missing")
  assert_eq(message.contains("\"range\":{\"start\":{\"line\":0,\"character\":0},\"end\":{\"line\":0,\"character\":7}}"), true)
}

test "LSP：文档打开与诊断发布" {
  let server = ready_server()
  let text_doc : Map[String, Json] = {
    "uri": Json::string("file:///test.dsl"),
    "text": Json::string("let x = 1 + true; x"),
    "version": Json::number(1.0),
  }
  let params = Json::object({ "textDocument": Json::object(text_doc) })
  let open = @mb-dsl-compiler.RpcRequest::notification("textDocument/didOpen", params)
  let outcome = @mb-dsl-compiler.handle_request(server, open)
  assert_eq(server.document_count(), 1)
  assert_eq(outcome.messages.length(), 1)
  assert_eq(outcome.messages[0].contains("publishDiagnostics"), true)
  assert_eq(outcome.messages[0].contains("E102"), true)

  let clean_doc : Map[String, Json] = {
    "uri": Json::string("file:///clean.dsl"),
    "text": Json::string("let y = 1; y + 2"),
    "version": Json::number(1.0),
  }
  let clean = @mb-dsl-compiler.RpcRequest::notification(
    "textDocument/didOpen",
    Json::object({ "textDocument": Json::object(clean_doc) }),
  )
  let clean_outcome = @mb-dsl-compiler.handle_request(server, clean)
  assert_eq(clean_outcome.messages[0].contains("\"diagnostics\":[]"), true)
}

test "LSP：文档变更与关闭" {
  let server = ready_server()
  let doc : Map[String, Json] = {
    "uri": Json::string("file:///a.dsl"),
    "text": Json::string("let x = 1"),
    "version": Json::number(1.0),
  }
  let _ = @mb-dsl-compiler.handle_request(server, @mb-dsl-compiler.RpcRequest::notification("textDocument/didOpen", Json::object({ "textDocument": Json::object(doc) })))

  let change_doc : Map[String, Json] = {
    "uri": Json::string("file:///a.dsl"),
    "text": Json::string("let x = 2 + true"),
    "version": Json::number(2.0),
  }
  let change_item : Map[String, Json] = { "text": Json::string("let x = 2 + true") }
  let change_params : Map[String, Json] = {
    "textDocument": Json::object(change_doc),
    "contentChanges": Json::array([Json::object(change_item)]),
  }
  let change_outcome = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::notification("textDocument/didChange", Json::object(change_params)),
  )
  assert_eq(change_outcome.messages.length(), 1)
  assert_eq(change_outcome.messages[0].contains("E102"), true)

  let close_doc : Map[String, Json] = { "uri": Json::string("file:///a.dsl") }
  let close_outcome = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::notification("textDocument/didClose", Json::object({ "textDocument": Json::object(close_doc) })),
  )
  assert_eq(server.document_count(), 0)
  assert_eq(close_outcome.messages[0].contains("\"diagnostics\":[]"), true)
}

test "LSP：hover 类型查询" {
  assert_eq(@mb-dsl-compiler.hover_at("let x = 42; x", 0, 4), "Int")
  assert_eq(@mb-dsl-compiler.hover_at("let s = \"hi\"; s", 0, 4), "String")
  assert_eq(@mb-dsl-compiler.hover_at("fn add(x : Int) -> Int = x; add(1)", 0, 2), "keyword fn")
  assert_eq(@mb-dsl-compiler.hover_at("", 0, 0), "")
  assert_eq(@mb-dsl-compiler.position_to_offset("abc\ndef", 1, 2), 6)
}

test "LSP：hover 与补全请求" {
  let server = ready_server()
  let text_doc : Map[String, Json] = {
    "uri": Json::string("file:///h.dsl"),
    "text": Json::string("let value = 123; value"),
    "version": Json::number(1.0),
  }
  let _ = @mb-dsl-compiler.handle_request(server, @mb-dsl-compiler.RpcRequest::notification("textDocument/didOpen", Json::object({ "textDocument": Json::object(text_doc) })))

  let pos : Map[String, Json] = {
    "line": Json::number(0.0),
    "character": Json::number(4.0),
  }
  let params : Map[String, Json] = {
    "textDocument": Json::object({ "uri": Json::string("file:///h.dsl") }),
    "position": Json::object(pos),
  }
  let hover = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(3), "textDocument/hover", Json::object(params)),
  )
  assert_eq(hover.messages[0].contains("contents"), true)
  assert_eq(hover.messages[0].contains("Int"), true)

  let completion = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(4), "textDocument/completion", Json::object(params)),
  )
  assert_eq(completion.messages[0].contains("\"label\":\"let\""), true)
  assert_eq(completion.messages[0].contains("\"label\":\"fn\""), true)
}

test "LSP：未知方法与定义跳转" {
  let server = ready_server()
  let unknown = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(9), "unknown/method", Json::empty_object()),
  )
  assert_eq(unknown.messages[0].contains("-32601"), true)

  let doc : Map[String, Json] = {
    "uri": Json::string("file:///d.dsl"),
    "text": Json::string("let value = 1; value + 2"),
    "version": Json::number(1.0),
  }
  let _ = @mb-dsl-compiler.handle_request(server, @mb-dsl-compiler.RpcRequest::notification("textDocument/didOpen", Json::object({ "textDocument": Json::object(doc) })))
  let pos : Map[String, Json] = { "line": Json::number(0.0), "character": Json::number(17.0) }
  let params : Map[String, Json] = {
    "textDocument": Json::object({ "uri": Json::string("file:///d.dsl") }),
    "position": Json::object(pos),
  }
  let definition = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(10), "textDocument/definition", Json::object(params)),
  )
  assert_eq(definition.messages[0].contains("file:///d.dsl"), true)
  assert_eq(
    definition.messages[0].contains("\"start\":{\"line\":0,\"character\":4},\"end\":{\"line\":0,\"character\":9}"),
    true,
  )
}

test "LSP：符号表静态提取" {
  let source = "struct Point { x: Int, y: Int }; let origin = Point { x: 1, y: 2 }; fn mag(p : Point) -> Int = p.x"
  let symbols = @mb-dsl-compiler.extract_symbols(source)
  assert_eq(symbols.length() >= 5, true)

  let names : Array[String] = []
  for symbol in symbols {
    names.push(symbol.name)
  }
  assert_eq(names.contains("Point"), true)
  assert_eq(names.contains("origin"), true)
  assert_eq(names.contains("mag"), true)
  assert_eq(names.contains("x"), true)
  assert_eq(names.contains("y"), true)

  match @mb-dsl-compiler.find_symbol(symbols, "mag") {
    Some(symbol) => {
      assert_eq(symbol.symbol_kind().kind_name(), "function")
      assert_eq(symbol.symbol_detail().contains("p : Point"), true)
      assert_eq(symbol.symbol_position() >= 0, true)
    }
    None => assert_eq(false, true)
  }

  match @mb-dsl-compiler.find_symbol(symbols, "origin") {
    Some(symbol) => assert_eq(symbol.symbol_kind().kind_name(), "variable")
    None => assert_eq(false, true)
  }

  let filtered = @mb-dsl-compiler.filter_symbols(symbols, "ma")
  assert_eq(filtered.length() >= 1, true)
  assert_eq(filtered[0].name, "mag")
}

test "LSP：动态补全包含文档符号" {
  let server = ready_server()
  let doc : Map[String, Json] = {
    "uri": Json::string("file:///sym.dsl"),
    "text": Json::string("let counter = 1; fn twice(n : Int) -> Int = n * 2"),
    "version": Json::number(1.0),
  }
  let _ = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::notification("textDocument/didOpen", Json::object({ "textDocument": Json::object(doc) })),
  )
  let pos : Map[String, Json] = { "line": Json::number(0.0), "character": Json::number(0.0) }
  let params : Map[String, Json] = {
    "textDocument": Json::object({ "uri": Json::string("file:///sym.dsl") }),
    "position": Json::object(pos),
  }
  let completion = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(11), "textDocument/completion", Json::object(params)),
  )
  assert_eq(completion.messages[0].contains("\"label\":\"counter\""), true)
  assert_eq(completion.messages[0].contains("\"label\":\"twice\""), true)
  assert_eq(completion.messages[0].contains("\"label\":\"let\""), true)
}

test "LSP：字段访问补全只返回字段" {
  let server = ready_server()
  let source = "struct Point { x: Int, y: Int }; let p = Point { x: 1, y: 2 }; p.x"
  let doc : Map[String, Json] = {
    "uri": Json::string("file:///field.dsl"),
    "text": Json::string(source),
    "version": Json::number(1.0),
  }
  let _ = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::notification("textDocument/didOpen", Json::object({ "textDocument": Json::object(doc) })),
  )
  // 光标放在 "p.x" 的点号后（x 的位置）
  let pos : Map[String, Json] = { "line": Json::number(0.0), "character": Json::number((source.length() - 1).to_double()) }
  let params : Map[String, Json] = {
    "textDocument": Json::object({ "uri": Json::string("file:///field.dsl") }),
    "position": Json::object(pos),
  }
  let completion = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(14), "textDocument/completion", Json::object(params)),
  )
  let text = completion.messages[0]
  assert_eq(text.contains("\"label\":\"x\""), true)
  assert_eq(text.contains("\"label\":\"y\""), true)
  assert_eq(text.contains("\"label\":\"let\""), false)
  assert_eq(text.contains("\"label\":\"Point\""), false)
}

test "LSP：真实定义跳转" {
  let server = ready_server()
  let source = "let alpha = 10; fn compute() -> Int = alpha + 1; compute()"
  let doc : Map[String, Json] = {
    "uri": Json::string("file:///def.dsl"),
    "text": Json::string(source),
    "version": Json::number(1.0),
  }
  let _ = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::notification("textDocument/didOpen", Json::object({ "textDocument": Json::object(doc) })),
  )
  // 光标放在 "alpha + 1" 中的 alpha（第 0 行第 40 字符）
  let pos : Map[String, Json] = { "line": Json::number(0.0), "character": Json::number(40.0) }
  let params : Map[String, Json] = {
    "textDocument": Json::object({ "uri": Json::string("file:///def.dsl") }),
    "position": Json::object(pos),
  }
  let definition = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(12), "textDocument/definition", Json::object(params)),
  )
  assert_eq(definition.messages[0].contains("file:///def.dsl"), true)
  assert_eq(
    definition.messages[0].contains("\"start\":{\"line\":0,\"character\":4},\"end\":{\"line\":0,\"character\":9}"),
    true,
  )
  assert_eq(definition.messages[0].contains("null"), false)

  // 光标在数字字面量上应返回 null（非符号）
  let doc2 : Map[String, Json] = {
    "uri": Json::string("file:///lit.dsl"),
    "text": Json::string("42 + 7"),
    "version": Json::number(1.0),
  }
  let _ = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::notification("textDocument/didOpen", Json::object({ "textDocument": Json::object(doc2) })),
  )
  let pos2 : Map[String, Json] = { "line": Json::number(0.0), "character": Json::number(0.0) }
  let params2 : Map[String, Json] = {
    "textDocument": Json::object({ "uri": Json::string("file:///lit.dsl") }),
    "position": Json::object(pos2),
  }
  let unknown = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(@mb-dsl-compiler.RequestId::number(13), "textDocument/definition", Json::object(params2)),
  )
  assert_eq(unknown.messages[0].contains("null"), true)
}

test "LSP：initialize 声明高级能力" {
  let server = @mb-dsl-compiler.LspServer::new()
  let init = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(
      @mb-dsl-compiler.RequestId::number(20),
      "initialize",
      Json::object({}),
    ),
  )
  let text = init.messages[0]
  assert_eq(text.contains("\"semanticTokensProvider\""), true)
  assert_eq(text.contains("\"signatureHelpProvider\""), true)
  assert_eq(text.contains("\"codeActionProvider\":true"), true)
  assert_eq(text.contains("\"tokenTypes\":[\"keyword\",\"variable\",\"function\""), true)
}

test "LSP：semantic tokens 返回类型化 token 数据" {
  let server = ready_server()
  let doc : Map[String, Json] = {
    "uri": Json::string("file:///tokens.dsl"),
    "text": Json::string("let x = 42; fn add(a : Int, b : Int) -> Int = a + b"),
    "version": Json::number(1.0),
  }
  let _ = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::notification("textDocument/didOpen", Json::object({ "textDocument": Json::object(doc) })),
  )
  let params : Map[String, Json] = {
    "textDocument": Json::object({ "uri": Json::string("file:///tokens.dsl") }),
  }
  let result = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(
      @mb-dsl-compiler.RequestId::number(21),
      "textDocument/semanticTokens/full",
      Json::object(params),
    ),
  )
  let text = result.messages[0]
  assert_eq(text.contains("\"result\":{\"data\":["), true)
  assert_eq(text.contains("\"data\":[],"), false)
}

test "LSP：签名帮助返回函数参数与活跃参数" {
  let server = ready_server()
  let source = "fn add(a : Int, b : Int) -> Int = a + b; add(1, 2)"
  let doc : Map[String, Json] = {
    "uri": Json::string("file:///sig.dsl"),
    "text": Json::string(source),
    "version": Json::number(1.0),
  }
  let _ = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::notification("textDocument/didOpen", Json::object({ "textDocument": Json::object(doc) })),
  )
  let pos : Map[String, Json] = {
    "line": Json::number(0.0),
    "character": Json::number((source.length() - 2).to_double()),
  }
  let params : Map[String, Json] = {
    "textDocument": Json::object({ "uri": Json::string("file:///sig.dsl") }),
    "position": Json::object(pos),
  }
  let result = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(
      @mb-dsl-compiler.RequestId::number(22),
      "textDocument/signatureHelp",
      Json::object(params),
    ),
  )
  let text = result.messages[0]
  assert_eq(text.contains("add(a: Int, b: Int) -> Int"), true)
  assert_eq(text.contains("\"label\":\"a: Int\""), true)
  assert_eq(text.contains("\"activeParameter\":1"), true)
}

test "LSP：代码动作为未定义变量提供 quickfix" {
  let server = ready_server()
  let doc : Map[String, Json] = {
    "uri": Json::string("file:///action.dsl"),
    "text": Json::string("missing"),
    "version": Json::number(1.0),
  }
  let _ = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::notification("textDocument/didOpen", Json::object({ "textDocument": Json::object(doc) })),
  )
  let start : Map[String, Json] = { "line": Json::number(0.0), "character": Json::number(0.0) }
  let end : Map[String, Json] = { "line": Json::number(0.0), "character": Json::number(7.0) }
  let range : Map[String, Json] = { "start": Json::object(start), "end": Json::object(end) }
  let diagnostic : Map[String, Json] = {
    "code": Json::string("E001"),
    "message": Json::string("undefined variable: missing"),
    "range": Json::object(range),
    "severity": Json::number(1.0),
  }
  let context : Map[String, Json] = { "diagnostics": Json::array([Json::object(diagnostic)]) }
  let params : Map[String, Json] = {
    "textDocument": Json::object({ "uri": Json::string("file:///action.dsl") }),
    "context": Json::object(context),
  }
  let result = @mb-dsl-compiler.handle_request(
    server,
    @mb-dsl-compiler.RpcRequest::new(
      @mb-dsl-compiler.RequestId::number(23),
      "textDocument/codeAction",
      Json::object(params),
    ),
  )
  let text = result.messages[0]
  assert_eq(text.contains("Declare variable 'missing'"), true)
  assert_eq(text.contains("let missing = 0;"), true)
  assert_eq(text.contains("\"kind\":\"quickfix\""), true)
}
