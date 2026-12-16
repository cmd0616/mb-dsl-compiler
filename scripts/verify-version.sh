#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

module_version=$(sed -n 's/^version = "\(.*\)"/\1/p' moon.mod)
source_version=$(sed -n '/pub fn product_version() -> String {/{n;s/^  "\(.*\)"$/\1/p;}' version.mbt)

if [ -z "$module_version" ] || [ -z "$source_version" ]; then
  echo "Unable to read product version from moon.mod or version.mbt" >&2
  exit 1
fi

if [ "$module_version" != "$source_version" ]; then
  echo "Version mismatch: moon.mod=$module_version version.mbt=$source_version" >&2
  exit 1
fi

if grep -nE '"[0-9]+\.[0-9]+\.[0-9]+"' cli.mbt repl.mbt lsp.mbt; then
  echo "Version literal found in cli.mbt, repl.mbt or lsp.mbt; use version.mbt instead" >&2
  exit 1
fi

echo "Version metadata consistent: $module_version"
