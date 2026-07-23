# trace-tail

`trace-tail` is a small terminal viewer for JSONL trace archives. It formats one JSON object per line into a compact, readable stream without jq, Python packages, or a runtime service.

## Quick start

```sh
git clone https://github.com/elj-01/trace-tail.git
cd trace-tail
printf '%s\n' '{"time":"2026-02-14T10:00:01Z","level":"info","event":"request.completed","service":"api","trace_id":"abc123","latency_ms":42,"msg":"GET /health 200"}' | ./bin/trace-tail
```

Expected output:

```text
2026-02-14T10:00:01Z INFO  request.completed service=api trace_id=abc123 latency_ms=42 GET /health 200
```

The default configuration keeps `info` and above, prints selected fields, and clips long messages.

## How it works

`bin/trace-tail` reads options and a small TOML configuration file, then streams records through `lib/tracefmt.awk`. The awk layer extracts flat JSON fields with regular expressions, normalizes level names, applies the minimum-level filter, and prints a single line per record.

The formatter is deliberately narrow. It targets trace archives produced by application loggers and keeps the pipeline inspectable with standard Unix tools.

## Options

| Flag | Default | Purpose |
| --- | --- | --- |
| `-c, --config FILE` | `config/trace-tail.toml` | Load display and filter settings |
| `-l, --level LEVEL` | `info` | Minimum level: `trace`, `debug`, `info`, `warn`, `error`, `fatal` |
| `-f, --fields LIST` | `service,trace_id,latency_ms` | Comma-separated field names |
| `-m, --max-message N` | `160` | Clip message values longer than N characters |
| `--color` | off | Enable ANSI level colors |
| `-h, --help` | | Print usage |
| `--version` | | Print version |

Files may be passed after the options. With no files, `trace-tail` reads standard input.

## Configuration

```toml
[display]
max_message = 160
color = false
separator = "  "

[fields]
names = "service,trace_id,latency_ms"

[filter]
min_level = "info"
```

Command-line flags override values loaded from the TOML file. The configuration parser is intentionally small and accepts one `key = value` pair per line inside a section.

## Field rules

- `time` is printed as-is when present.
- `level` is uppercased and padded to five characters.
- `event` is required for a readable line; missing values print as `trace`.
- `msg` is the final free-text segment and is clipped with `...`.
- Missing selected fields are omitted rather than printed as empty pairs.

## Development and tests

```sh
./tests/run-tests.sh
bash -n bin/trace-tail
shellcheck -S error bin/trace-tail tests/run-tests.sh
```

The test harness writes temporary JSONL fixtures, exercises filtering and truncation, and checks the invalid-level exit path.

## Limitations and license

The parser handles flat JSON objects with string or scalar values. Nested objects, arrays, and escaped Unicode are outside its scope. Released under the MIT license; see `LICENSE`.
