#!/usr/bin/env bash
set -euo pipefail

# Usage: brew-tasks.sh [timeout]
TIMEOUT="${1:-300}"

#gtimeout "$TIMEOUT" bash -c "brew update;brew upgrade;brew upgrade --greedy;brew cleanup --prune=all;brew autoremove"
gtimeout "$TIMEOUT" bash -c "brew update;brew upgrade;brew cleanup --prune=all;brew autoremove"
