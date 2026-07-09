#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

CONFIG="$TMP_DIR/trace-tail.toml"
INPUT="$TMP_DIR/trace.jsonl"

cat > "$CONFIG" <<'TOML'
[display]
max_message = 40
color = false
separator = " "

[fields]
names = "service,trace_id,latency_ms"

[filter]
min_level = "info"
TOML

cat > "$INPUT" <<'JSONL'
{"time":"2026-02-14T10:00:01Z","level":"debug","event":"cache.lookup","service":"api","trace_id":"dbg1","latency_ms":2,"msg":"cache miss"}
{"time":"2026-02-14T10:00:02Z","level":"info","event":"request.completed","service":"api","trace_id":"abc123","latency_ms":42,"msg":"GET /health 200"}
{"time":"2026-02-14T10:00:03Z","level":"warn","event":"queue.depth","service":"worker","trace_id":"wrk9","latency_ms":180,"msg":"queue depth above threshold for more than five seconds"}
JSONL

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

assert_contains() {
  local haystack="$1"
  local needle="$2"
  [[ "$haystack" == *"$needle"* ]] || fail "expected output to contain: $needle"
}

assert_not_contains() {
  local haystack="$1"
  local needle="$2"
  [[ "$haystack" != *"$needle"* ]] || fail "expected output to omit: $needle"
}

output=$("$ROOT_DIR/bin/trace-tail" --config "$CONFIG" "$INPUT")
assert_contains "$output" "INFO  request.completed"
assert_contains "$output" "service=api"
assert_contains "$output" "trace_id=abc123"
assert_not_contains "$output" "cache.lookup"

filtered=$("$ROOT_DIR/bin/trace-tail" --config "$CONFIG" --level warn "$INPUT")
assert_contains "$filtered" "WARN  queue.depth"
assert_not_contains "$filtered" "request.completed"

truncated=$("$ROOT_DIR/bin/trace-tail" --config "$CONFIG" --max-message 20 "$INPUT")
assert_contains "$truncated" "queue depth above..."
assert_not_contains "$truncated" "for more than five seconds"

if "$ROOT_DIR/bin/trace-tail" --config "$CONFIG" --level verbose "$INPUT" >/dev/null 2>&1; then
  fail "invalid level should exit nonzero"
fi

printf 'ok: trace-tail tests passed\n'
