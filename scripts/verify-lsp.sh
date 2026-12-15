#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

MOON=${MOON:-moon}

if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 required for LSP smoke test" >&2
  exit 1
fi

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

# 构造 LSP 初始化 → 打开文档 → hover → 补全 → 关闭 → 退出 的帧序列
python3 - "$TMP_DIR/input.bin" <<'PY'
import sys

messages = [
    '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}',
    '{"jsonrpc":"2.0","method":"initialized","params":{}}',
    '{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"file:///smoke.dsl","languageId":"mb-dsl","version":1,"text":"let x = 42; x + 1"}}}',
    '{"jsonrpc":"2.0","id":2,"method":"textDocument/hover","params":{"textDocument":{"uri":"file:///smoke.dsl"},"position":{"line":0,"character":4}}}',
    '{"jsonrpc":"2.0","id":3,"method":"textDocument/completion","params":{"textDocument":{"uri":"file:///smoke.dsl"},"position":{"line":0,"character":0}}}',
    '{"jsonrpc":"2.0","id":4,"method":"shutdown","params":null}',
    '{"jsonrpc":"2.0","method":"exit","params":null}',
]

with open(sys.argv[1], 'wb') as out:
    for message in messages:
        body = message.encode('utf-8')
        out.write(b'Content-Length: ' + str(len(body)).encode('ascii') + b'\r\n\r\n')
        out.write(body)
PY

"$MOON" run cmd/lsp < "$TMP_DIR/input.bin" > "$TMP_DIR/output.bin"

python3 - "$TMP_DIR/output.bin" <<'PY'
import sys

data = open(sys.argv[1], 'rb').read().decode('utf-8')

checks = {
    'initialize capabilities': 'hoverProvider',
    'publishDiagnostics': 'textDocument/publishDiagnostics',
    'hover type': '`Int`',
    'completion items': '"label":"let"',
    'shutdown result': '"result":null',
}

for name, needle in checks.items():
    if needle not in data:
        print('LSP smoke check failed: ' + name + ' (missing ' + needle + ')', file=sys.stderr)
        sys.exit(1)

print('LSP smoke test passed')
PY
