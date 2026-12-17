// JSON-RPC 2.0 协议层：消息解析、构造与标准错误码。
// 纯逻辑实现，便于单元测试；IO 帧读写由 cmd/lsp 入口负责。

/// JSON-RPC 2.0 标准错误码。
pub struct RpcError {
  code : Int
  message : String
}

/// 创建 JSON-RPC 错误。
pub fn RpcError::new(code : Int, message : String) -> RpcError {
  { code: code, message: message }
}

/// 解析错误（-32700）。
pub fn RpcError::parse_error(message : String) -> RpcError {
  RpcError::new(-32700, message)
}

/// 无效请求（-32600）。
pub fn RpcError::invalid_request(message : String) -> RpcError {
  RpcError::new(-32600, message)
}

/// 方法未找到（-32601）。
pub fn RpcError::method_not_found(message : String) -> RpcError {
  RpcError::new(-32601, message)
}

/// 无效参数（-32602）。
pub fn RpcError::invalid_params(message : String) -> RpcError {
  RpcError::new(-32602, message)
}

/// 内部错误（-32603）。
pub fn RpcError::internal_error(message : String) -> RpcError {
  RpcError::new(-32603, message)
}

/// 请求 ID：数字或字符串。
pub enum RequestId {
  Num(Int)
  Str(String)
  Null
  NoId
}

/// 构造数字请求 ID。
pub fn RequestId::number(value : Int) -> RequestId {
  Num(value)
}

/// 构造字符串请求 ID。
pub fn RequestId::text(value : String) -> RequestId {
  Str(value)
}

/// 构造显式 null 请求 ID。
pub fn RequestId::null() -> RequestId {
  Null
}

/// 构造通知使用的无 ID。
pub fn RequestId::no_id() -> RequestId {
  NoId
}

/// 请求 ID 转为 JSON。
pub fn RequestId::to_json(self : RequestId) -> Json {
  match self {
    Num(value) => Json::number(value.to_double())
    Str(value) => Json::string(value)
    Null => Json::null()
    NoId => Json::null()
  }
}

/// 从 JSON 解析请求 ID。
pub fn RequestId::from_json(value : Json) -> RequestId? {
  match value {
    Number(number, ..) => Some(Num(number.to_int()))
    String(text) => Some(Str(text))
    Null => Some(Null)
    _ => None
  }
}

/// JSON-RPC 请求（含通知：id 为 NoId 时无需响应）。
pub struct RpcRequest {
  id : RequestId
  method_name : String
  params : Json
  is_notification : Bool
}

/// 创建带 ID 的请求。
pub fn RpcRequest::new(id : RequestId, method_name : String, params : Json) -> RpcRequest {
  { id: id, method_name: method_name, params: params, is_notification: false }
}

/// 创建通知（无 ID）。
pub fn RpcRequest::notification(method_name : String, params : Json) -> RpcRequest {
  { id: NoId, method_name: method_name, params: params, is_notification: true }
}

/// 解析单条 JSON-RPC 消息。采用手工解析以精确区分协议错误码。
pub fn parse_request(text : String) -> Result[RpcRequest, RpcError] {
  let json = try @json.parse(text) catch {
    err => return Err(RpcError::parse_error("invalid JSON: " + err.to_string()))
  }
  let obj = match json {
    Object(map) => map
    _ => return Err(RpcError::invalid_request("request must be a JSON object"))
  }
  if obj.get("jsonrpc") != Some(Json::string("2.0")) {
    return Err(RpcError::invalid_request("jsonrpc must be \"2.0\""))
  }
  let method_value = match obj.get("method") {
    Some(String(method_name)) => method_name
    _ => return Err(RpcError::invalid_request("missing or invalid 'method'"))
  }
  let params = match obj.get("params") {
    Some(value) => value
    None => Json::empty_object()
  }
  match obj.get("id") {
    Some(id_value) => {
      match RequestId::from_json(id_value) {
        Some(id) => Ok(RpcRequest::new(id, method_value, params))
        None => Err(RpcError::invalid_request("invalid 'id': expected number, string, or null"))
      }
    }
    None => Ok(RpcRequest::notification(method_value, params))
  }
}

/// 从 JSON 对象取字符串字段。
pub fn json_string(obj : Map[String, Json], key : String) -> String? {
  match obj.get(key) {
    Some(String(value)) => Some(value)
    _ => None
  }
}

/// 从 JSON 对象取整数字段。
pub fn json_int(obj : Map[String, Json], key : String) -> Int? {
  match obj.get(key) {
    Some(Number(value, ..)) => Some(value.to_int())
    _ => None
  }
}

/// 从 JSON 取对象。
pub fn json_object(value : Json) -> Map[String, Json]? {
  match value {
    Object(map) => Some(map)
    _ => None
  }
}

/// 构造成功的 JSON-RPC 响应。
pub fn success_response(id : RequestId, result : Json) -> String {
  let fields : Map[String, Json] = {
    "jsonrpc": Json::string("2.0"),
    "id": id.to_json(),
    "result": result,
  }
  Json::object(fields).stringify()
}

/// 构造错误的 JSON-RPC 响应。
pub fn error_response(id : RequestId, error : RpcError) -> String {
  let error_obj : Map[String, Json] = {
    "code": Json::number(error.code.to_double()),
    "message": Json::string(error.message),
  }
  let fields : Map[String, Json] = {
    "jsonrpc": Json::string("2.0"),
    "id": id.to_json(),
    "error": Json::object(error_obj),
  }
  Json::object(fields).stringify()
}

/// 跳过一个换行（LF 或 CRLF）。
pub fn skip_newline(text : String, index : Int) -> Int {
  if text[index] == '\r' && index + 1 < text.length() && text[index + 1] == '\n' {
    index + 2
  } else {
    index + 1
  }
}

/// 单个 UTF-16 code unit 对应的 UTF-8 字节数。
fn utf8_unit_bytes(unit : UInt16) -> Int {
  let cp = unit.to_int()
  if cp < 128 {
    1
  } else if cp < 2048 {
    2
  } else if cp < 0xD800 || cp > 0xDFFF {
    3
  } else {
    2
  }
}

/// 计算字符串的 UTF-8 字节长度（Content-Length 必须使用字节数）。
pub fn utf8_byte_length(text : String) -> Int {
  let mut total = 0
  let mut i = 0
  while i < text.length() {
    total += utf8_unit_bytes(text[i])
    i += 1
  }
  total
}

/// 从字符索引 start 起，找到累计 target_bytes 字节后的字符索引。
fn byte_offset_to_char_index(text : String, start : Int, target_bytes : Int) -> Int {
  let mut consumed = 0
  let mut i = start
  while i < text.length() && consumed < target_bytes {
    consumed += utf8_unit_bytes(text[i])
    i += 1
  }
  i
}

/// 从单行 header 中提取 Content-Length；无有效值返回 0。
pub fn content_length_from_header_line(line : String) -> Int {
  let lower = line.trim().to_lower()
  let prefix = "content-length:"
  if !lower.has_prefix(prefix) {
    return 0
  }
  let digits = line.trim()[prefix.length():]
  let mut value = 0
  let mut i = 0
  while i < digits.length() {
    let c = digits[i]
    if c >= '0' && c <= '9' {
      value = value * 10 + (c.to_int() - '0'.to_int())
    }
    i += 1
  }
  value
}

/// 从 LSP 输入流中解析所有 JSON-RPC 帧的 body。
pub fn parse_frames(input : String) -> Array[String] {
  let frames : Array[String] = []
  let mut i = 0
  while i < input.length() {
    let mut length = 0
    let mut header_done = false
    while i < input.length() && !header_done {
      let line_start = i
      while i < input.length() && input[i] != '\n' {
        i += 1
      }
      let line = input[line_start:i].trim().to_owned()
      if line.length() == 0 {
        header_done = true
      } else {
        length = content_length_from_header_line(line)
      }
      if i < input.length() {
        i = skip_newline(input, i)
      }
    }
    if !header_done || length <= 0 {
      break
    }
    if utf8_byte_length(input[i:].to_owned()) < length {
      break
    }
    let body_end = byte_offset_to_char_index(input, i, length)
    if body_end > input.length() {
      break
    }
    frames.push(input[i:body_end].to_owned())
    i = body_end
  }
  frames
}

/// 构造 LSP 通知（无 ID 的 JSON-RPC 消息）。
pub fn notification_message(method_name : String, params : Json) -> String {
  let fields : Map[String, Json] = {
    "jsonrpc": Json::string("2.0"),
    "method": Json::string(method_name),
    "params": params,
  }
  Json::object(fields).stringify()
}
