// 性能基准：编译器核心管线、LSP 与协议层的稳态吞吐量。

test "bench: tokenize + parse small program" (b : @bench.T) {
  b.bench(fn() {
    b.keep(parse("let x = 1; let y = 2; x + y").length())
  })
}

test "bench: full compile small program" (b : @bench.T) {
  b.bench(fn() {
    b.keep(compile("let x = 1; let y = 2; x + y", CompileConfig::default()).value.as_int())
  })
}

test "bench: lint generic function" (b : @bench.T) {
  b.bench(fn() {
    b.keep(lint("fn identity[T](x : T) -> T = x; let n = identity(42)").len())
  })
}

test "bench: semantic tokens generation" (b : @bench.T) {
  let source = "let x = 42; fn add(a : Int, b : Int) -> Int = a + b; add(x, 1)"
  b.bench(fn() {
    b.keep(semantic_tokens_full(source).stringify().length())
  })
}

test "bench: json rpc round trip" (b : @bench.T) {
  b.bench(fn() {
    let text = success_response(RequestId::number(1), Json::null())
    match parse_request(text) {
      Ok(request) => b.keep(request.method_name.length())
      Err(err) => b.keep(err.code)
    }
  })
}
