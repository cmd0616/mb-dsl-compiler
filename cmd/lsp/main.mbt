// mb-dsl-compiler LSP 入口：基于 stdio 的 JSON-RPC 帧读写。
// 运行：moon run cmd/lsp

/// 写出一个 LSP 帧。
async fn write_frame(message : String) -> Unit raise {
  @stdio.stdout.text.write("Content-Length: ")
  @stdio.stdout.text.write(@compiler.utf8_byte_length(message).to_string())
  @stdio.stdout.text.write("\r\n\r\n")
  @stdio.stdout.text.write(message)
}

/// 处理单条消息，返回是否退出。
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

async fn main {
  let input = @stdio.stdin.text.read_all()
  let server = @compiler.LspServer::new()
  let frames = @compiler.parse_frames(input)
  let mut running = true
  for frame in frames {
    if running && frame.length() > 0 {
      running = !process_message(server, frame)
    }
  }
}
