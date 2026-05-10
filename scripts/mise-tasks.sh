#!/usr/bin/env bash
set -euo pipefail

# Usage: mise-tasks.sh [timeout]
TIMEOUT="${1:-300}"

gtimeout "$TIMEOUT" bash -c "mise upgrade"
