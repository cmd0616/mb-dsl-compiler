// 源码位置映射：把语句索引映射到源码字符偏移，供语义诊断使用。

/// 源码映射信息。
pub struct SourceMap {
  statement_starts : Array[Int]
}

/// 创建空映射。
pub fn SourceMap::new() -> SourceMap {
  { statement_starts: [] }
}

/// 从源码构建映射。
pub fn SourceMap::from_source(src : String) -> SourceMap {
  let tokens = tokenize(src)
  let starts : Array[Int] = []
  let mut expects_stmt = true
  for token in tokens {
    if token.kind == Eof && token.text == "" {
      break
    }
    if token.kind == Semicolon {
      expects_stmt = true
    } else if expects_stmt {
      starts.push(token.position)
      expects_stmt = false
    }
  }
  { statement_starts: starts }
}

/// 语句数量。
pub fn SourceMap::len(self : SourceMap) -> Int {
  self.statement_starts.length()
}

/// 取语句起始位置，越界时返回 0。
pub fn SourceMap::position_of(self : SourceMap, statement : Int) -> Int {
  if statement >= 0 && statement < self.statement_starts.length() {
    self.statement_starts[statement]
  } else {
    0
  }
}
