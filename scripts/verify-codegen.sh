#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$ROOT/.codegen-check"
ROOT_WIN="$(printf '%s' "$ROOT" | sed -E 's#^/mnt/([a-zA-Z])/#\1:/#; s#^/([a-zA-Z])/#\1:/#')"
TMP_DIR_WIN="$ROOT_WIN/.codegen-check"
SOURCE='fn firstString(xs : Array[String]) -> String = first(xs); let xs : Array[String] = ["a", "b"]; firstString(xs)'
STRUCT_SOURCE='struct Point { x: Int, y: Int }; let p = Point { x: 1, y: 2 }; p.x'
GENERIC_SOURCE='fn identity[T](x : T) -> T = x; identity(42)'

cd "$ROOT"
rm -rf "$TMP_DIR"
mkdir -p "$TMP_DIR"
trap 'rm -rf "$TMP_DIR"' EXIT

MOON="${MOON:-moon}"
if ! command -v "$MOON" >/dev/null 2>&1; then
  if [ -x "/mnt/e/MoonBit/bin/moon.exe" ]; then
    MOON="/mnt/e/MoonBit/bin/moon.exe"
  elif [ -x "/e/MoonBit/bin/moon.exe" ]; then
    MOON="/e/MoonBit/bin/moon.exe"
  else
    echo "moon not found; set MOON to the moon executable" >&2
    exit 1
  fi
fi

printf 'pkgtype(kind: "executable")\n' > "$TMP_DIR/moon.pkg"

"$MOON" run cmd/main -- codegen "$SOURCE" \
  | sed -n '/^code:$/,$p' \
  | tail -n +2 > "$TMP_DIR/main.mbt"

if ! grep -q '^fn main()' "$TMP_DIR/main.mbt"; then
  echo "generated code does not contain fn main" >&2
  exit 1
fi

"$MOON" check "$TMP_DIR_WIN"
echo "generated code check passed"

# 验证 struct 定义、构造与字段访问的生成代码可编译
"$MOON" run cmd/main -- codegen "$STRUCT_SOURCE" \
  | sed -n '/^code:$/,$p' \
  | tail -n +2 > "$TMP_DIR/main.mbt"

if ! grep -q '^struct Point' "$TMP_DIR/main.mbt"; then
  echo "generated struct code does not contain struct definition" >&2
  exit 1
fi

"$MOON" check "$TMP_DIR_WIN"
echo "generated struct code check passed"

# 验证泛型函数的生成代码可编译
"$MOON" run cmd/main -- codegen "$GENERIC_SOURCE" \
  | sed -n '/^code:$/,$p' \
  | tail -n +2 > "$TMP_DIR/main.mbt"

if ! grep -q '^fn\[T\] identity' "$TMP_DIR/main.mbt"; then
  echo "generated generic code does not contain generic function" >&2
  exit 1
fi

"$MOON" check "$TMP_DIR_WIN"
echo "generated generic code check passed"
