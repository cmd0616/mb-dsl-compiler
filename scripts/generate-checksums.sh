#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

OUT_DIR="checksums"
OUT_FILE="$OUT_DIR/SHA256SUMS.txt"
mkdir -p "$OUT_DIR"
: > "$OUT_FILE"

# 对所有受版本控制的源码、配置与文档生成 SHA-256 校验和，
# 便于发布产物完整性核对。
while IFS= read -r file; do
  if [ -f "$file" ]; then
    if command -v sha256sum >/dev/null 2>&1; then
      sha256sum "$file" >> "$OUT_FILE"
    elif command -v shasum >/dev/null 2>&1; then
      shasum -a 256 "$file" >> "$OUT_FILE"
    else
      echo "sha256sum or shasum required" >&2
      exit 1
    fi
  fi
done < <(git ls-files)

echo "Generated $OUT_FILE ($(wc -l < "$OUT_FILE" | tr -d ' ') entries)"
