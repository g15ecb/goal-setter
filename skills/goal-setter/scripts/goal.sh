#!/usr/bin/env bash
# Create, check, copy or run a /goal prompt file.
set -euo pipefail

MAX=4000 # Claude Code's limit on the length of a goal condition

usage() {
  cat >&2 <<'EOF'
usage: goal.sh new <slug>                   create .goals/<slug>/ and print its path
       goal.sh check <file>                 validate a prompt file
       goal.sh copy <file>                  validate, print, and copy to the clipboard
       goal.sh run <file> [claude options]  validate, then run in a headless session
EOF
  exit 2
}

die() { echo "goal.sh: $*" >&2; exit 1; }

check() {
  [ -f "$1" ] || die "no such file: $1"
  prompt=$(cat "$1")
  case $prompt in
    "/goal "*) ;;
    *) die "$1 must start with '/goal '" ;;
  esac
  local condition=${prompt#/goal } length
  [[ $condition =~ [^[:space:]] ]] || die "the condition is empty"
  length=$(printf %s "$condition" | wc -m | tr -d ' ')
  [ "$length" -le "$MAX" ] ||
    die "the condition is $length characters and the limit is $MAX; move background into plan.md"
  echo "condition: $length/$MAX characters" >&2
}

copy() {
  printf '%s\n' "$prompt"
  local tool
  for tool in pbcopy wl-copy "xclip -selection clipboard" clip.exe; do
    command -v "${tool%% *}" >/dev/null || continue
    # shellcheck disable=SC2086 # the tool may carry options
    if printf %s "$prompt" | $tool >/dev/null 2>&1; then
      echo "copied to the clipboard" >&2
      return
    fi
  done
  echo "no clipboard available; copy the text above" >&2
}

run() {
  command -v claude >/dev/null || die "claude is not on PATH"
  local id
  id=$(uuidgen 2>/dev/null || cat /proc/sys/kernel/random/uuid) || die "can't generate a session id"
  id=$(printf %s "$id" | tr '[:upper:]' '[:lower:]')
  echo "goal session: $id"
  echo "open it after the run: claude --resume $id"
  # Passing the prompt as one quoted argument keeps its backticks and $ literal.
  exec claude -p "$prompt" --session-id "$id" "$@" </dev/null
}

[ $# -ge 2 ] || usage
command=$1
target=$2
shift 2

case $command in
  new)
    [[ $target =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "the slug may use only a-z, 0-9 and -"
    [ ! -e ".goals/$target" ] || die ".goals/$target already exists; choose another slug"
    mkdir -p ".goals/$target"
    [ -e .goals/.gitignore ] || echo '*' >.goals/.gitignore
    echo ".goals/$target"
    ;;
  check) check "$target" ;;
  copy) check "$target"; copy ;;
  run) check "$target"; run "$@" ;;
  *) usage ;;
esac
