#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

MOON=${MOON:-moon}
if ! command -v "$MOON" >/dev/null 2>&1; then
  echo "moon not found; set MOON to the moon executable" >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 required for LSP client integration test" >&2
  exit 1
fi

# Editors must launch the compiled binary; `moon run` does not forward stdin.
BIN="_build/native/debug/build/cmd/lsp/lsp.exe"
if [ ! -x "$BIN" ] && [ -f "_build/native/debug/build/cmd/lsp/lsp" ]; then
  BIN="_build/native/debug/build/cmd/lsp/lsp"
fi

"$MOON" build >/dev/null

if [ ! -x "$BIN" ] && [ ! -f "$BIN" ]; then
  echo "LSP binary not found after build" >&2
  exit 1
fi

PROJECT_ROOT="$(pwd)" LSP_BIN="$BIN" python3 - <<'PY'
import json
import os
import queue
import re
import subprocess
import sys
import threading
import time

binary = os.environ["LSP_BIN"]
with open(os.path.join(os.environ["PROJECT_ROOT"], "moon.mod"), encoding="utf-8") as handle:
    match = re.search(r'^version = "([^"]+)"', handle.read(), re.MULTILINE)
if match is None:
    print("LSP client integration test failed: unable to read version from moon.mod", file=sys.stderr)
    sys.exit(1)
expected_version = match.group(1)


def frame(message):
    body = json.dumps(message, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    return b"Content-Length: " + str(len(body)).encode("ascii") + b"\r\n\r\n" + body


proc = subprocess.Popen(
    [binary],
    stdin=subprocess.PIPE,
    stdout=subprocess.PIPE,
    stderr=subprocess.DEVNULL,
    bufsize=0,
)
inbox = queue.Queue()
pending = []


def fail(message):
    print("LSP client integration test failed: " + message, file=sys.stderr)
    proc.kill()
    sys.exit(1)


def read_frame():
    header = b""
    while b"\r\n\r\n" not in header:
        byte = proc.stdout.read(1)
        if not byte:
            raise RuntimeError("server closed stdout before a complete frame header")
        header += byte
    length = 0
    for line in header.decode("ascii").split("\r\n"):
        if line.lower().startswith("content-length:"):
            length = int(line.split(":", 1)[1].strip())
    if length <= 0:
        raise RuntimeError("invalid Content-Length in frame header")
    body = b""
    while len(body) < length:
        chunk = proc.stdout.read(length - len(body))
        if not chunk:
            raise RuntimeError("server closed stdout before a complete frame body")
        body += chunk
    return json.loads(body.decode("utf-8"))


def reader_loop():
    try:
        while True:
            inbox.put(read_frame())
    except Exception as exc:
        inbox.put({"__reader_error__": str(exc)})
        return


threading.Thread(target=reader_loop, daemon=True).start()


def next_message(timeout):
    if pending:
        return pending.pop(0)
    try:
        message = inbox.get(timeout=timeout)
    except queue.Empty:
        fail("timed out waiting for a server message")
    if "__reader_error__" in message:
        fail("reader error: " + message["__reader_error__"])
    return message


def wait_for_id(request_id, timeout=10):
    deadline = time.time() + timeout
    while time.time() < deadline:
        message = next_message(max(0.05, deadline - time.time()))
        if message.get("id") == request_id and ("result" in message or "error" in message):
            if "error" in message:
                fail("request %d returned error: %s" % (request_id, json.dumps(message["error"])))
            return message["result"]
        pending.append(message)
    fail("timed out waiting for response id %d" % request_id)


def wait_notification(method, timeout=10, predicate=None):
    deadline = time.time() + timeout
    while time.time() < deadline:
        message = next_message(max(0.05, deadline - time.time()))
        if message.get("method") == method and (predicate is None or predicate(message)):
            return message
        pending.append(message)
    fail("timed out waiting for notification " + method)


def send(message):
    proc.stdin.write(frame(message))
    proc.stdin.flush()


def request(request_id, method, params):
    send({"jsonrpc": "2.0", "id": request_id, "method": method, "params": params})
    return wait_for_id(request_id)


def notify(method, params):
    send({"jsonrpc": "2.0", "method": method, "params": params})


def text_document(uri, text, version):
    return {"uri": uri, "languageId": "mb-dsl", "version": version, "text": text}


def position(line, character):
    return {"line": line, "character": character}


def labels(items):
    return {item.get("label") for item in items}


started = time.time()
initialize = request(1, "initialize", {"processId": None, "rootUri": None, "capabilities": {}})
for capability in (
    "hoverProvider",
    "completionProvider",
    "definitionProvider",
    "semanticTokensProvider",
    "signatureHelpProvider",
    "codeActionProvider",
):
    if capability not in initialize.get("capabilities", {}):
        fail("initialize response missing " + capability)
if initialize.get("serverInfo", {}).get("version") != expected_version:
    fail("initialize response version is not " + expected_version)
notify("initialized", {})
print("initialize responded in %.2fs with full capabilities" % (time.time() - started))

uri_a = "file:///client-a.dsl"
source_a = "let value = 42; value"
notify("textDocument/didOpen", {"textDocument": text_document(uri_a, source_a, 1)})
wait_notification("textDocument/publishDiagnostics")

hover = request(2, "textDocument/hover", {
    "textDocument": {"uri": uri_a},
    "position": position(0, 4),
})
if "`Int`" not in hover.get("contents", {}).get("value", ""):
    fail("hover did not return Int")

completion = request(3, "textDocument/completion", {
    "textDocument": {"uri": uri_a},
    "position": position(0, 0),
})
completion_labels = labels(completion)
if "value" not in completion_labels or "let" not in completion_labels:
    fail("completion missing dynamic or static candidates: %s" % sorted(completion_labels))

definition = request(4, "textDocument/definition", {
    "textDocument": {"uri": uri_a},
    "position": position(0, 17),
})
if definition.get("uri") != uri_a:
    fail("definition returned the wrong document uri")
if definition.get("range") != {
    "start": position(0, 4),
    "end": position(0, 9),
}:
    fail("definition returned an inexact range: %s" % json.dumps(definition.get("range")))

tokens = request(5, "textDocument/semanticTokens/full", {
    "textDocument": {"uri": uri_a},
})
if not isinstance(tokens.get("data"), list) or len(tokens["data"]) == 0:
    fail("semantic tokens response contained no encoded tokens")
print("hover, completion, definition and semantic tokens passed with matched response ids")

source_b = "struct Point { x: Int, y: Int }; let p = Point { x: 1, y: 2 }; p.x"
notify("textDocument/didChange", {
    "textDocument": {"uri": uri_a, "version": 2},
    "contentChanges": [{"text": source_b}],
})
wait_notification("textDocument/publishDiagnostics")

field_completion = request(6, "textDocument/completion", {
    "textDocument": {"uri": uri_a},
    "position": position(0, source_b.index("p.x") + 2),
})
field_labels = labels(field_completion)
if field_labels != {"x", "y"}:
    fail("field completion expected only x/y, got %s" % sorted(field_labels))
print("didChange refreshed diagnostics and field completion returned only struct fields")

uri_c = "file:///client-signature.dsl"
signature_source = "fn add(a : Int, b : Int) -> Int = a + b; add(1, 2)"
notify("textDocument/didOpen", {
    "textDocument": text_document(uri_c, signature_source, 1),
})
wait_notification("textDocument/publishDiagnostics")
signature = request(7, "textDocument/signatureHelp", {
    "textDocument": {"uri": uri_c},
    "position": position(0, len(signature_source) - 2),
})
if signature.get("activeParameter") != 1:
    fail("signature help activeParameter was not 1")
if not any("add(a: Int, b: Int) -> Int" in item.get("label", "") for item in signature.get("signatures", [])):
    fail("signature help did not return the add signature")
print("signature help passed over a second open document")

uri_d = "file:///client-action.dsl"
action_source = "missing"
notify("textDocument/didOpen", {
    "textDocument": text_document(uri_d, action_source, 1),
})
diagnostic_notification = wait_notification(
    "textDocument/publishDiagnostics",
    predicate=lambda message: any(
        item.get("code") == "E001"
        for item in message.get("params", {}).get("diagnostics", [])
    ),
)
diagnostics = diagnostic_notification["params"]["diagnostics"]
code_actions = request(8, "textDocument/codeAction", {
    "textDocument": {"uri": uri_d},
    "range": diagnostics[0]["range"],
    "context": {"diagnostics": diagnostics},
})
if not any("Declare variable 'missing'" in item.get("title", "") for item in code_actions):
    fail("code action did not offer the missing-variable quickfix: diagnostics=" + json.dumps(diagnostics, ensure_ascii=False) + " actions=" + json.dumps(code_actions, ensure_ascii=False))
if not any("let missing = 0;" in json.dumps(item) for item in code_actions):
    fail("code action did not provide the expected edit")
print("diagnostics-driven code action passed")

request(9, "shutdown", None)
notify("exit", None)
proc.stdin.close()
try:
    proc.wait(timeout=5)
except subprocess.TimeoutExpired:
    proc.kill()
    fail("server did not exit after shutdown")

print("LSP client integration session passed")
PY
