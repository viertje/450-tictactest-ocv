#!/usr/bin/env bash
# Reads, without changing anything, which version of each part runs in an environment.
# Needs: VERSION_URL (backend, nginx /version) and FRONTEND_URL (frontend, /version.txt).
# Output (key=value, ready for $GITHUB_OUTPUT): backend=<version|none> frontend=<version|none>
set -uo pipefail

read_version() {
    # Anything that does not look like a version (error page, empty answer) counts as "none".
    local value
    value=$(curl -fsS --max-time 10 "$1" 2> /dev/null | tr -d '[:space:]' || true)
    if [[ "$value" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then echo "$value"; else echo none; fi
}

echo "backend=$(read_version "${VERSION_URL:?VERSION_URL is not set}")"
echo "frontend=$(read_version "${FRONTEND_URL:?FRONTEND_URL is not set}/version.txt")"
