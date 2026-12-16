// 单一产品元数据来源：CLI、REPL、LSP 与发布校验共用。

/// 产品名称。
pub fn product_name() -> String {
  "mb-dsl-compiler"
}

/// 产品版本；必须与 moon.mod 的 version 保持一致。
pub fn product_version() -> String {
  "0.9.1"
}

/// 产品版本横幅文本。
pub fn product_version_text() -> String {
  product_name() + " " + product_version() + "\n"
}
