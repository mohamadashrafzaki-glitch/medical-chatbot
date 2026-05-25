#!/usr/bin/env bash
# Install repo-local git hooks into .git/hooks/.
# Run once after cloning: bash scripts/setup-hooks.sh
set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
HOOKS_SRC="${REPO_ROOT}/scripts/hooks"
# git rev-parse --git-common-dir resolves to the main .git dir even in worktrees.
HOOKS_DST="$(git rev-parse --git-common-dir)/hooks"

echo "Installing git hooks from scripts/hooks/ ..."

for hook_file in "${HOOKS_SRC}"/*; do
  hook_name="$(basename "$hook_file")"
  dst="${HOOKS_DST}/${hook_name}"

  if [ -e "$dst" ] && [ ! -L "$dst" ]; then
    echo "  SKIP $hook_name — custom hook already exists at ${dst} (not a symlink)"
    echo "        Merge manually if needed."
    continue
  fi

  cp "$hook_file" "$dst"
  chmod +x "$dst"
  echo "  INSTALLED $hook_name"
done

echo ""
echo "Done. Hooks active:"
ls -1 "${HOOKS_DST}" | grep -v '\.sample$' | sed 's/^/  /'
