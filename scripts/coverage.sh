#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COVERAGE_DIR="$ROOT/coverage"
MOON="${MOON:-moon}"
if ! command -v "$MOON" >/dev/null 2>&1; then
  if [ -x "/mnt/e/MoonBit/bin/moon.exe" ]; then
    MOON="/mnt/e/MoonBit/bin/moon.exe"
  fi
fi

cd "$ROOT"
mkdir -p "$COVERAGE_DIR"

echo "==> Running instrumented tests"
"$MOON" coverage analyze > "$COVERAGE_DIR/analyze.txt" 2>&1

echo "==> Generating summary report"
"$MOON" coverage report -f summary > "$COVERAGE_DIR/summary.txt" 2>&1

echo "==> Generating HTML report"
"$MOON" coverage report -f html -o "$COVERAGE_DIR/html" > "$COVERAGE_DIR/html.log" 2>&1 || true

cat "$COVERAGE_DIR/summary.txt"

python3 - "$COVERAGE_DIR/summary.txt" <<'PY'
import re
import sys

covered = 0
total = 0
with open(sys.argv[1], encoding="utf-8") as report:
    for line in report:
        if line.strip().startswith("Total:"):
            continue
        match = re.match(r"\s*([^:]+):\s*(\d+)/(\d+)", line)
        if match:
            covered += int(match.group(2))
            total += int(match.group(3))
if total:
    print(f"Overall line coverage: {covered}/{total} ({100.0 * covered / total:.1f}%)")
else:
    print("No coverage data collected")
PY
