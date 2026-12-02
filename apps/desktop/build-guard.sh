#!/usr/bin/env bash
# Single-source-of-truth desktop build guard.
# Always runs from the canonical worktree — refuse to build from anywhere else.

set -euo pipefail

CANONICAL_WORKTREE="/Users/admin/.hermes/hermes-agent/apps/desktop"

if [[ "$(cd "$(dirname "$0")" && pwd)" != "$(dirname "$CANONICAL_WORKTREE")" ]]; then
  echo "ERROR: This script must be run from the canonical worktree: $CANONICAL_WORKTREE" >&2
  echo "       Current: $(pwd)" >&2
  exit 1
fi

export PATH="/Users/admin/.hermes/tools/node-26.12.1-darwin-arm64/bin:$PATH"

echo "Building desktop app from: $CANONICAL_WORKTREE"
pnpm run build

echo ""
echo "Build complete. Dist at: $CANONICAL_WORKTREE/dist/"
echo "Verify fixes:"
echo "  rg 'AUTO_RECONNECT_BUDGET_MS' $CANONICAL_WORKTREE/dist/electron-main.mjs"
echo "  rg '__hermesQuietFailure__' $CANONICAL_WORKTREE/dist/electron-main.mjs"