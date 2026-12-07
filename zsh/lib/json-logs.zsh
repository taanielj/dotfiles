# Streams stdin and pretty-prints JSON log lines. bat colours JSON lines as JSON and the rest as a log.
jsonl() {
    # Command form merges stderr, where loggers usually write
    if (( $# )); then
        setopt localoptions pipefail
        "$@" 2>&1 | jsonl
        return
    fi
    if command -v bat &>/dev/null; then
        _jsonl_pretty | bat -pp -l "JSON Log" --color=always # bat/syntaxes/json-log.sublime-syntax
    else
        _jsonl_pretty
    fi
}

# Output stays uncoloured here and gets its colours downstream, because bat mangles pre-coloured input.
# One jq for the whole stream: a jq per line costs seconds on a 1000-line tail.
# --unbuffered keeps followed logs streaming.
_jsonl_pretty() {
    # A leading timestamp is stripped so JSON detection works; lines that don't parse pass through as they are
    jq -R -r --unbuffered '
        . as $line
        | ((capture("^[0-9TZ:.+-]+\\s+(?<json>\\{.*\\})\\s*$").json) // $line) as $content
        | if ($content | test("^\\{.*\\}$")) then (try ($content | fromjson) catch $line) else $line end
    '
}
