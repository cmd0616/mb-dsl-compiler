// mb-dsl-compiler LSP 入口：基于 stdio 的流式 JSON-RPC 帧读写。
// 运行：moon run cmd/lsp
// 采用逐帧读取并立即响应，兼容编辑器长连接（无需等待 EOF）。

/// 写出一个 LSP 帧（Content-Length 按 UTF-8 字节数）。
async fn write_frame(message : String) -> Unit raise {
  @stdio.stdout.text.write("Content-Length: ")
  @stdio.stdout.text.write(@compiler.utf8_byte_length(message).to_string())
  @stdio.stdout.text.write("\r\n\r\n")
  @stdio.stdout.text.write(message)
}

/// 从 header 文本中提取 Content-Length；无有效值返回 0。
fn header_content_length(header : String) -> Int {
  let mut result = 0
  for raw_line in header.split("\n") {
    let line = raw_line.trim()
    let lower = line.to_lower()
    if lower.has_prefix("content-length:") {
      let digits = line[15:].trim()
      let mut value = 0
      let mut i = 0
      while i < digits.length() {
        let c = digits[i]
        if c >= '0' && c <= '9' {
          value = value * 10 + (c.to_int() - '0'.to_int())
        }
        i += 1
      }
      result = value
    }
  }
  result
}

/// 处理单条消息，返回是否应退出。
async fn process_message(server : @compiler.LspServer, body : String) -> Bool raise {
  match @compiler.parse_request(body) {
    Err(error) => {
      write_frame(@compiler.error_response(@compiler.RequestId::no_id(), error))
      false
    }
    Ok(request) => {
      let outcome = @compiler.handle_request(server, request)
      for message in outcome.messages {
        write_frame(message)
      }
      outcome.should_exit
    }
  }
}

/// 读取一帧 body；返回 None 表示 EOF。
async fn read_frame_body() -> String? raise {
  let header_bytes = @stdio.stdin.read_until(b"\r\n\r\n", include_delimiter=false)
  match header_bytes {
    None => None
    Some(bytes) => {
      let header = @utf8.decode_lossy(bytes)
      let length = header_content_length(header)
      if length <= 0 {
        return Some("")
      }
      let body_bytes = @stdio.stdin.read_exactly(length)
      Some(@utf8.decode_lossy(body_bytes))
    }
  }
}

async fn main {
  let server = @compiler.LspServer::new()
  let mut running = true
  while running {
    match read_frame_body() {
      None => break
      Some(body) => {
        if body.length() > 0 {
          running = !(process_message(server, body))
        }
      }
    }
  }
}
