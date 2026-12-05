#!/bin/sh
# gh owns ~/.config/gh. This repo must not track it or un-ignore it.
set -eu

script_dir=$(CDPATH='' cd "$(dirname "$0")" && pwd)
root=$(CDPATH='' cd "$script_dir/../.." && pwd)

explain() {
  cat >&2 <<'EOF'
Do not track dotfiles/config/gh, and do not un-ignore it in .gitignore.
gh owns ~/.config/gh. Syncing config.yml caused a self-referencing symlink
(51254ab). bf67762 deleted the file, but the gitignore exception stayed,
and 90279a4 committed config.yml again with git_protocol: https after
a5d5156 and bf67762 had set ssh. On a new machine run:
  gh config set git_protocol ssh
EOF
}

# Return 0 when rev is clean, 1 when it tracks or un-ignores gh config.
clean_rev() {
  rev=$1
  dirty=0
  names=$(git -C "$root" ls-tree -r --name-only "$rev" -- dotfiles/config/gh)
  if [ -n "$names" ]; then
    printf '%s tracks:\n%s\n' "$rev" "$names" >&2
    dirty=1
  fi
  if git -C "$root" show "$rev:.gitignore" | grep -nE '^!.*config/gh' >&2; then
    printf '%s un-ignores config/gh\n' "$rev" >&2
    dirty=1
  fi
  [ "$dirty" -eq 0 ]
}

# Return 0 when the worktree is clean, 1 when the weed is present.
clean_worktree() {
  dirty=0
  tracked=$(git -C "$root" ls-files -- 'dotfiles/config/gh' 'dotfiles/config/gh/*')
  if [ -n "$tracked" ]; then
    printf '%s\n' "$tracked" >&2
    dirty=1
  fi
  if grep -nE '^!.*config/gh' "$root/.gitignore" >&2; then
    dirty=1
  fi
  if [ "$dirty" -ne 0 ]; then
    explain
    return 1
  fi
  return 0
}

self_test() {
  printf 'self-test: expecting 90279a4 to be rejected\n'
  if clean_rev 90279a4; then
    printf 'self-test FAILED: 90279a4 was accepted\n' >&2
    return 1
  fi
  printf 'self-test: 90279a4 rejected\n'

  printf 'self-test: expecting bf67762 to be rejected (file gone, un-ignore left)\n'
  if clean_rev bf67762; then
    printf 'self-test FAILED: bf67762 was accepted\n' >&2
    return 1
  fi
  printf 'self-test: bf67762 rejected\n'

  if ! clean_worktree; then
    printf 'self-test FAILED: working tree was rejected\n' >&2
    return 1
  fi
  printf 'self-test passed: 90279a4 and bf67762 rejected, worktree accepted\n'
}

if [ "${1:-}" = "--self-test" ]; then
  self_test
  exit 0
fi

clean_worktree
