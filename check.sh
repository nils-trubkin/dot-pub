#!/usr/bin/env bash
#
# Local CI: lint the shell and Lua files in this repo.
# Run before committing (the same checks can later run in GitHub Actions).

set -euo pipefail

cd "$(dirname "$0")"

status=0

if command -v shellcheck &>/dev/null; then
    echo "==> shellcheck"
    shellcheck install.sh check.sh || status=1
else
    echo "shellcheck not found — install it (dnf/apt/pacman install shellcheck," >&2
    echo "or grab a static binary from https://github.com/koalaman/shellcheck/releases)" >&2
    status=1
fi

if command -v stylua &>/dev/null; then
    echo "==> stylua"
    stylua --check .config || status=1
else
    echo "stylua not found — install it (cargo install stylua," >&2
    echo "or grab a binary from https://github.com/JohnnyMorganz/StyLua/releases)" >&2
    status=1
fi

if [[ $status -eq 0 ]]; then
    echo "All checks passed."
fi
exit $status