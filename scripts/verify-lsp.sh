#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

MOON=${MOON:-moon}
if ! command -v "$MOON" >/dev/null 2>&1; then
  if [ -x "/mnt/e/MoonBit/bin/moon.exe" ]; then
    MOON="/mnt/e/MoonBit/bin/moon.exe"
  fi
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 required for LSP smoke test" >&2
  exit 1
fi

# 优先使用编译产物（编辑器集成应使用二进制，moon run 不转发 stdin）
BIN="_build/native/debug/build/cmd/lsp/lsp.exe"
if [ ! -x "$BIN" ] && [ -f "_build/native/debug/build/cmd/lsp/lsp" ]; then
  BIN="_build/native/debug/build/cmd/lsp/lsp"
fi

"$MOON" build >/dev/null

if [ ! -x "$BIN" ] && [ ! -f "$BIN" ]; then
  echo "LSP binary not found after build" >&2
  exit 1
fi

LSP_BIN="$BIN" python3 - <<'PY'
import os
import subprocess
import sys
import time

binary = os.environ["LSP_BIN"]

def frame(obj):
    body = obj.encode("utf-8")
    return b"Content-Length: " + str(len(body)).encode("ascii") + b"\r\n\r\n" + body

def read_message(proc):
    header = b""
    while b"\r\n\r\n" not in header:
        c = proc.stdout.read(1)
        if not c:
            return None
        header += c
    length = 0
    for line in header.decode("ascii").split("\r\n"):
        if line.lower().startswith("content-length:"):
            length = int(line.split(":", 1)[1].strip())
    return proc.stdout.read(length).decode("utf-8")

proc = subprocess.Popen(
    [binary],
    stdin=subprocess.PIPE,
    stdout=subprocess.PIPE,
    stderr=subprocess.DEVNULL,
    bufsize=0,
)

def fail(message):
    print("LSP smoke test failed: " + message, file=sys.stderr)
    proc.kill()
    sys.exit(1)

# 关键：先只发 initialize，不关闭 stdin，验证流式即时响应（不会死锁）
proc.stdin.write(frame('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'))
proc.stdin.flush()
start = time.time()
init_response = read_message(proc)
if init_response is None:
    fail("no initialize response before EOF (deadlock)")
if "hoverProvider" not in init_response:
    fail("initialize response missing capabilities")
print("streaming initialize responded in %.2fs" % (time.time() - start))

# 逐帧继续发送：打开文档 → hover → 补全 → 退出
proc.stdin.write(frame('{"jsonrpc":"2.0","method":"initialized","params":{}}'))
doc = '{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"file:///smoke.dsl","languageId":"mb-dsl","version":1,"text":"let value = 42; value"}}}'
proc.stdin.write(frame(doc))
proc.stdin.flush()
diag = read_message(proc)
if diag is None or "publishDiagnostics" not in diag:
    fail("didOpen did not publish diagnostics")

proc.stdin.write(frame('{"jsonrpc":"2.0","id":2,"method":"textDocument/hover","params":{"textDocument":{"uri":"file:///smoke.dsl"},"position":{"line":0,"character":4}}}'))
proc.stdin.flush()
hover = read_message(proc)
if hover is None or "`Int`" not in hover:
    fail("hover did not return Int type")

proc.stdin.write(frame('{"jsonrpc":"2.0","id":3,"method":"textDocument/completion","params":{"textDocument":{"uri":"file:///smoke.dsl"},"position":{"line":0,"character":0}}}'))
proc.stdin.flush()
completion = read_message(proc)
if completion is None or '"label":"value"' not in completion:
    fail("completion missing dynamic symbol 'value'")

proc.stdin.write(frame('{"jsonrpc":"2.0","id":4,"method":"textDocument/definition","params":{"textDocument":{"uri":"file:///smoke.dsl"},"position":{"line":0,"character":17}}}'))
proc.stdin.flush()
definition = read_message(proc)
if definition is None or "range" not in definition or "null" in definition:
    fail("definition did not resolve symbol location")

proc.stdin.write(frame('{"jsonrpc":"2.0","id":5,"method":"shutdown","params":null}'))
proc.stdin.flush()
shutdown = read_message(proc)
if shutdown is None or '"result":null' not in shutdown:
    fail("shutdown response missing")

proc.stdin.write(frame('{"jsonrpc":"2.0","method":"exit","params":null}'))
proc.stdin.flush()
proc.stdin.close()
try:
    proc.wait(timeout=5)
except subprocess.TimeoutExpired:
    proc.kill()

print("LSP streaming smoke test passed")
PY
