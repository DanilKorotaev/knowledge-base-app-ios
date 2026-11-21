#!/usr/bin/env bash
# CI SwiftLint gate (`.swiftlint-strict.yml`). Must exit 0 with zero violations.
# `.swiftlint.yml` matches the same thresholds and rules.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

if ! command -v swiftlint >/dev/null 2>&1; then
  echo "error: swiftlint not found on PATH" >&2
  echo "Install: brew install swiftlint" >&2
  exit 127
fi

CONFIG="${SWIFTLINT_CONFIG:-.swiftlint-strict.yml}"
echo "Running SwiftLint with config: ${CONFIG} (swiftlint $(swiftlint version))"
# --strict: treat warnings as errors so CI fails on any violation.
swiftlint lint --config "$CONFIG" --strict --reporter xcode
