#!/bin/sh
# Reject a global [credential] helper in dotfiles/.gitconfig.
# URL-scoped helpers (github.com, gist.github.com, heroku, azure) are fine.
set -eu

script_dir=$(CDPATH='' cd "$(dirname "$0")" && pwd)
root=$(CDPATH='' cd "$script_dir/../.." && pwd)

explain() {
  cat >&2 <<'EOF'
Remove the unscoped [credential] block (the blank `helper =` and
git-credential-manager). a5d5156 deleted it because that blank helper
clears the macOS osxkeychain fallback and GCM is unused. da0dedd pasted
a live ~/.gitconfig and restored the block. Keep URL-scoped helpers
([credential "https://github.com"] and the gist, heroku, and azure sections).
EOF
}

# Return 0 when the file is clean, 1 when the weed is present.
scan_file() {
  file=$1
  label=$2
  line_no=0
  hit=0
  while IFS= read -r line || [ -n "$line" ]; do
    line_no=$((line_no + 1))
    trimmed=$(printf '%s' "$line" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')
    case $trimmed in
      '[credential]'*)
        hit=1
        printf '%s:%s: unscoped [credential] section\n' "$label" "$line_no" >&2
        ;;
    esac
    case $line in
      *git-credential-manager*)
        hit=1
        printf '%s:%s: git-credential-manager helper\n' "$label" "$line_no" >&2
        ;;
    esac
  done <"$file"
  if [ "$hit" -ne 0 ]; then
    explain
    return 1
  fi
  return 0
}

# Scan the staged file, which is what the commit will contain.
scan_index() {
  staged=$(mktemp)
  git -C "$root" show :dotfiles/.gitconfig >"$staged"
  status=0
  scan_file "$staged" 'dotfiles/.gitconfig' || status=1
  rm -f "$staged"
  return "$status"
}

self_test() {
  bad=$(mktemp)
  good=$(mktemp)
  trap 'rm -f "$bad" "$good"' EXIT
  git -C "$root" show da0dedd:dotfiles/.gitconfig >"$bad"
  git -C "$root" show a5d5156:dotfiles/.gitconfig >"$good"

  printf 'self-test: expecting da0dedd to be rejected\n'
  if scan_file "$bad" 'da0dedd:dotfiles/.gitconfig'; then
    printf 'self-test FAILED: da0dedd was accepted\n' >&2
    return 1
  fi
  printf 'self-test: da0dedd rejected\n'

  printf 'self-test: expecting a5d5156 to pass\n'
  if ! scan_file "$good" 'a5d5156:dotfiles/.gitconfig'; then
    printf 'self-test FAILED: a5d5156 was rejected\n' >&2
    return 1
  fi

  for header in '[credential] # note' '[credential] helper = store' '[ Credential ]'; do
    printf '%s\n' "$header" >"$bad"
    if scan_file "$bad" "$header" 2>/dev/null; then
      printf 'self-test FAILED: %s was accepted\n' "$header" >&2
      return 1
    fi
  done
  printf '[credential "https://github.com"] # note\n' >"$good"
  if ! scan_file "$good" 'scoped header with trailing text'; then
    printf 'self-test FAILED: a scoped header with trailing text was rejected\n' >&2
    return 1
  fi

  if ! scan_index; then
    printf 'self-test FAILED: index was rejected\n' >&2
    return 1
  fi
  printf 'self-test passed: da0dedd rejected, a5d5156 and the index accepted\n'
}

if [ "${1:-}" = "--self-test" ]; then
  self_test
  exit 0
fi

scan_index
