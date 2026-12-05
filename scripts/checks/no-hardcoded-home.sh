#!/bin/sh
# Reject /Users/<name>/ in files that get linked into the home directory.
# $HOME and ~ follow the account that is actually logged in.
set -eu

script_dir=$(CDPATH='' cd "$(dirname "$0")" && pwd)
root=$(CDPATH='' cd "$script_dir/../.." && pwd)
pattern='/Users/[A-Za-z0-9._-]+/'

explain() {
  cat >&2 <<'EOF'
Use $HOME or ~ instead of /Users/<name>/.
Tracked config has used both /Users/doug and /Users/tabuchid. 90279a4
renamed only the Doom vault path to /Users/tabuchid and left /Users/doug
in .zshenv, Cursor settings, and zshrc.d, so the other account's paths
stay dead. Drop a setting that only existed to point at the other
account's home (snowflake.connectionsConfigFile) and let the tool use
its default under the real home directory.
EOF
}

# Return 0 when rev still contains the weed (matches found).
has_weed_rev() {
  rev=$1
  git -C "$root" grep -n -E -e "$pattern" "$rev" -- dotfiles >&2
}

# Return 0 when the worktree is clean.
clean_worktree() {
  if git -C "$root" grep -n -E -e "$pattern" -- dotfiles >&2; then
    explain
    return 1
  fi
  return 0
}

self_test() {
  doug=$(git -C "$root" grep -E -h -e '/Users/doug/' 90279a4 -- dotfiles | wc -l | tr -d ' ')
  tab=$(git -C "$root" grep -E -h -e '/Users/tabuchid/' 90279a4 -- dotfiles | wc -l | tr -d ' ')
  if [ "$doug" -lt 1 ] || [ "$tab" -lt 1 ]; then
    printf 'self-test FAILED: 90279a4 should contain both /Users/doug (%s) and /Users/tabuchid (%s)\n' "$doug" "$tab" >&2
    return 1
  fi
  printf 'self-test: 90279a4 has /Users/doug (%s) and /Users/tabuchid (%s)\n' "$doug" "$tab"

  printf 'self-test: expecting 90279a4 to be rejected\n'
  if has_weed_rev 90279a4; then
    printf 'self-test: 90279a4 rejected\n'
  else
    printf 'self-test FAILED: 90279a4 was accepted\n' >&2
    return 1
  fi

  if ! clean_worktree; then
    printf 'self-test FAILED: working tree was rejected\n' >&2
    return 1
  fi
  printf 'self-test passed: 90279a4 rejected, worktree accepted\n'
}

if [ "${1:-}" = "--self-test" ]; then
  self_test
  exit 0
fi

clean_worktree
