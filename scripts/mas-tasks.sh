#!/usr/bin/env bash
set -euo pipefail

# Usage: mas-tasks.sh [timeout]
TIMEOUT="${1:-300}"

gtimeout "$TIMEOUT" bash -c "mas upgrade"
