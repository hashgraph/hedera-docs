#!/usr/bin/env bash
# post-edit-check.sh — Multi-stack auto-validation for PostToolUse hook
# Detects file type from the hook JSON on stdin and runs the appropriate checker.
# Output is truncated to last 20 lines to avoid flooding agent context.
# PASS output goes to stdout (debug log only). A JSON or MDX FAIL goes to
# stderr with exit 2, which shows it to Claude so it can fix the file it
# just edited.

set -euo pipefail

# Extract the file path from the hook input.
# Claude Code passes the hook payload as JSON on stdin; Edit/Write put the
# path at .tool_input.file_path.
INPUT=$(cat)
FILE=$(printf '%s' "$INPUT" | python3 -c 'import sys, json; print(json.load(sys.stdin).get("tool_input", {}).get("file_path", ""))' 2>/dev/null || true)

# If we couldn't extract a file path, exit silently
if [ -z "$FILE" ]; then
  exit 0
fi

# Get the file extension
EXT="${FILE##*.}"

case "$EXT" in
  ts|tsx)
    # TypeScript — run type checker
    if command -v npx &>/dev/null && [ -f "tsconfig.json" ]; then
      echo "=== TypeScript Check ==="
      npx tsc --noEmit 2>&1 | tail -20 || true
    fi
    ;;
  py)
    # Python — run ruff (fast linter), fallback to py_compile
    if command -v ruff &>/dev/null; then
      echo "=== Python Lint (ruff) ==="
      ruff check "$FILE" 2>&1 | tail -20 || true
    elif command -v python3 &>/dev/null; then
      echo "=== Python Syntax Check ==="
      python3 -m py_compile "$FILE" 2>&1 || true
    elif command -v python &>/dev/null; then
      echo "=== Python Syntax Check ==="
      python -m py_compile "$FILE" 2>&1 || true
    fi
    ;;
  rs)
    # Rust — run cargo check
    if command -v cargo &>/dev/null; then
      echo "=== Rust Check ==="
      cargo check 2>&1 | tail -20 || true
    fi
    ;;
  go)
    # Go — run go vet
    if command -v go &>/dev/null; then
      echo "=== Go Vet ==="
      go vet ./... 2>&1 | tail -20 || true
    fi
    ;;
  json)
    # JSON — validate syntax (critical for docs.json navigation)
    if command -v python3 &>/dev/null; then
      echo "=== JSON Validation ==="
      if python3 -m json.tool "$FILE" > /dev/null 2>&1; then
        echo "PASS: $FILE is valid JSON"
      else
        echo "FAIL: invalid JSON - run: python3 -m json.tool $FILE" >&2
        exit 2
      fi
    fi
    ;;
  mdx)
    # MDX — check for duplicate imports (causes Mintlify acorn parse errors).
    # Skip lines inside ``` or ~~~ code fences: sample code often repeats
    # imports such as `import { network } from "hardhat";`.
    echo "=== MDX Duplicate Import Check ==="
    DUPES=$(awk '/^[[:space:]]*(```|~~~)/ { infence = !infence; next } !infence && /^import .+ from / { sub(/\r$/, ""); print }' "$FILE" 2>/dev/null | sort | uniq -d || true)
    if [ -n "$DUPES" ]; then
      {
        echo "FAIL: Duplicate import(s) in $FILE:"
        echo "$DUPES" | while read -r line; do echo "  $line"; done
      } >&2
      exit 2
    else
      echo "PASS: No duplicate imports"
    fi
    ;;
  *)
    # Unknown file type — silent no-op
    ;;
esac

exit 0
