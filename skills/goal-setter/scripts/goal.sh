#!/usr/bin/env bash
# Create, check or copy a /goal prompt file.
set -euo pipefail

MAX=4000 # Claude Code's limit on the length of a goal condition

usage() {
  cat >&2 <<'EOF'
usage: goal.sh new <slug>    create .goals/<slug>/ and print its path
       goal.sh check <file>  validate a prompt file
       goal.sh copy <file>   validate, print, and copy to the clipboard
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
  for tool in pbcopy wl-copy "xclip -selection clipboard"; do
    command -v "${tool%% *}" >/dev/null || continue
    # pbcopy garbles non-ASCII text unless LC_ALL itself names a UTF-8 locale.
    # shellcheck disable=SC2086 # the tool may carry options
    if printf %s "$prompt" | LC_ALL=en_US.UTF-8 $tool >/dev/null 2>&1; then
      echo "copied to the clipboard" >&2
      return
    fi
  done
  echo "no clipboard available; copy the text above" >&2
}

[ $# -eq 2 ] || usage
command=$1
target=$2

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
  *) usage ;;
esac
