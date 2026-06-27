# tracefmt.awk formats flat JSONL trace records for trace-tail.
# It uses only POSIX awk features.

function trim(value) {
  sub(/^[[:space:]]+/, "", value)
  sub(/[[:space:]]+$/, "", value)
  return value
}

function unescape(value,    out, i, ch, count) {
  out = ""
  count = length(value)
  for (i = 1; i <= count; i++) {
    ch = substr(value, i, 1)
    if (ch == "\\") {
      i++
      ch = substr(value, i, 1)
      if (ch == "n") out = out "\n"
      else if (ch == "t") out = out "\t"
      else if (ch == "r") out = out "\r"
      else out = out ch
    } else {
      out = out ch
    }
  }
  return out
}

function extract(line, key,    pattern, rest, out, i, ch, escaped, count) {
  pattern = quote key quote "[[:space:]]*:[[:space:]]*"
  if (match(line, pattern) == 0) {
    return ""
  }
  rest = substr(line, RSTART + RLENGTH)
  if (substr(rest, 1, 1) == quote) {
    rest = substr(rest, 2)
    out = ""
    escaped = 0
    count = length(rest)
    for (i = 1; i <= count; i++) {
      ch = substr(rest, i, 1)
      if (escaped) {
        out = out "\\" ch
        escaped = 0
      } else if (ch == "\\") {
        escaped = 1
      } else if (ch == quote) {
        break
      } else {
        out = out ch
      }
    }
    return unescape(out)
  }
  if (match(rest, /^[^,}[:space:]]+/)) {
    return substr(rest, RSTART, RLENGTH)
  }
  return ""
}

function level_rank(value) {
  value = tolower(trim(value))
  if (value == "trace") return 0
  if (value == "debug") return 1
  if (value == "info") return 2
  if (value == "warn") return 3
  if (value == "error") return 4
  if (value == "fatal") return 5
  return 2
}

function level_color(value) {
  if (use_color != "true") return ""
  value = tolower(value)
  if (value == "trace") return "\033[90m"
  if (value == "debug") return "\033[36m"
  if (value == "info") return "\033[32m"
  if (value == "warn") return "\033[33m"
  if (value == "error") return "\033[31m"
  if (value == "fatal") return "\033[1;31m"
  return ""
}

function pad_level(value) {
  value = toupper(value)
  while (length(value) < 5) value = value " "
  return value
}

function clip(value, limit) {
  if (limit > 0 && length(value) > limit) {
    if (limit <= 3) return substr(value, 1, limit)
    return substr(value, 1, limit - 3) "..."
  }
  return value
}

BEGIN {
  quote = sprintf("%c", 34)
  reset = "\033[0m"
  minimum = level_rank(min_level)
  if (separator == "") separator = " "
}

{
  if ($0 == "") next
  level = extract($0, "level")
  if (level == "") level = "info"
  if (level_rank(level) < minimum) next

  stamp = extract($0, "time")
  event = extract($0, "event")
  if (event == "") event = "trace"
  message = clip(extract($0, "msg"), max_message)
  color = level_color(level)

  if (stamp != "") printf "%s ", stamp
  printf "%s%s%s %s", color, pad_level(level), reset, event

  count = split(field_names, fields, ",")
  for (i = 1; i <= count; i++) {
    name = trim(fields[i])
    if (name == "") continue
    value = extract($0, name)
    if (value != "") printf "%s%s=%s", separator, name, value
  }
  if (message != "") printf "%s%s", separator, message
  printf "\n"
}
