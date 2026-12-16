#!/usr/bin/env bash
# Claude Code hook (SessionStart, UserPromptSubmit, Stop): titles the Rex pane with the
# place it runs, then the session's /rename name, else its generated topic. The place is
# the repo's folder name (a worktree's main checkout, as zsh and nvim show it), else the cwd's.
# Claude titles the pane itself on /rename and a new topic; the next hook adds the place back.
[[ $TERM_PROGRAM == rex ]] || exit 0

input=$(cat)
transcript=$(jq -r '.transcript_path // empty' <<<"$input")
cwd=$(jq -r '.cwd // empty' <<<"$input")

title=
if [[ -f $transcript ]]; then
    # Message text holds these with escaped quotes, which the pattern skips
    title=$(grep -hE '"type":"(custom-title|ai-title)"' "$transcript" | jq -rs '
        (map(select(.type == "custom-title")) | last | .customTitle)
        // (map(select(.type == "ai-title")) | last | .aiTitle) // empty')
fi

# The common dir is the main checkout's .git. Outside a repo or in a bare one, use the cwd
common=$(git -C "$cwd" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
if [[ $common == */.git ]]; then
    place=$(basename "$(dirname "$common")")
else
    place=$(basename "$cwd")
fi
title="$place${title:+ · $title}"

# Hooks may run without a controlling terminal: take Claude's, up the parent chain
pid=$PPID
while [[ $pid -gt 1 ]]; do
    tty=$(ps -o tty= -p "$pid" | tr -d ' ')
    [[ -n $tty && $tty != '??' ]] && break
    pid=$(ps -o ppid= -p "$pid" | tr -d ' ')
done
[[ -n $tty && $tty != '??' && -w /dev/$tty ]] || exit 0
printf '\e]2;%s\a' "$title" >"/dev/$tty"
