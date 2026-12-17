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
  SourceMap::from_offsets(statement_starts(src, true))
}

/// 从预先计算的语句偏移构建映射（多模块合并场景）。
pub fn SourceMap::from_offsets(starts : Array[Int]) -> SourceMap {
  { statement_starts: starts }
}

/// 扫描源码，收集每条语句的起始偏移。
/// include_decls=true 时把 module/import 声明也当作语句起点（单文件兼容行为）。
pub fn statement_starts(src : String, include_decls : Bool) -> Array[Int] {
  let tokens = tokenize(src)
  let starts : Array[Int] = []
  let mut expects_stmt = true
  let mut skip_decl = false
  for token in tokens {
    if token.kind == Eof && token.text == "" {
      break
    }
    if skip_decl {
      if token.kind == Semicolon {
        skip_decl = false
        expects_stmt = true
      }
      continue
    }
    if token.kind == KwModule || token.kind == KwImport {
      if include_decls && expects_stmt {
        starts.push(token.position)
      }
      skip_decl = true
      expects_stmt = false
    } else if token.kind == Semicolon {
      expects_stmt = true
    } else if expects_stmt {
      starts.push(token.position)
      expects_stmt = false
    }
  }
  starts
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
