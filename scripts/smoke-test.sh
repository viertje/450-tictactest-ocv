#!/usr/bin/env bash
# Smoke tests: does the environment run at all, and does it report the expected versions?
# Read-only: only GET requests, nothing in the environment changes. Fails (exit 1) on any problem.
#
# Needs (environment variables, taken from the GitHub Environment, nothing is hard-wired):
#   VERSION_URL         where the backend reports its version (nginx /version)
#   FRONTEND_URL        base URL of the frontend (no trailing slash)
#   CONSOLE_URL         URL of the web console (ttyd)
#   EXPECTED_BACKEND    version the backend must report
#   EXPECTED_FRONTEND   version the frontend must serve in version.txt
#
# Which behaviour belongs to which requirement is in docs/Testkonzept.md (TZ-S01 to TZ-S03).
set -uo pipefail

: "${VERSION_URL:?VERSION_URL is not set}" "${FRONTEND_URL:?FRONTEND_URL is not set}"
: "${CONSOLE_URL:?CONSOLE_URL is not set}" "${EXPECTED_BACKEND:?EXPECTED_BACKEND is not set}"
: "${EXPECTED_FRONTEND:?EXPECTED_FRONTEND is not set}"

failures=0
report=""

record() { # status, test goal, text
    printf '%s  %s  %s\n' "$1" "$2" "$3"
    report+="| $1 | $2 | $3 |"$'\n'
    if [ "$1" = "FAIL" ]; then failures=$((failures + 1)); fi
}

# Services need a moment after a restart, so a check retries for a short while.
retry() { # attempts, command...
    local attempts=$1 i
    shift
    for ((i = 1; i <= attempts; i++)); do
        "$@" && return 0
        sleep "${SMOKE_WAIT:-5}"
    done
    return 1
}

backend_reports() {
    local got
    got=$(curl -fsS --max-time 5 "$VERSION_URL" 2> /dev/null | tr -d '[:space:]')
    [ "$got" = "$EXPECTED_BACKEND" ]
}
frontend_serves() {
    local got
    got=$(curl -fsS --max-time 5 "$FRONTEND_URL/version.txt" 2> /dev/null | tr -d '[:space:]')
    [ "$got" = "$EXPECTED_FRONTEND" ]
}
page_reachable() {
    [ "$(curl -s -o /dev/null --max-time 5 -w '%{http_code}' "$1")" = "200" ]
}

if retry 24 backend_reports; then
    record PASS TZ-S01 "backend reports $EXPECTED_BACKEND"
else
    record FAIL TZ-S01 "backend does not report $EXPECTED_BACKEND (it says: '$(curl -s --max-time 5 "$VERSION_URL" | head -c 40)')"
fi

if retry 12 frontend_serves && page_reachable "$FRONTEND_URL/"; then
    record PASS TZ-S02 "frontend is reachable and serves version $EXPECTED_FRONTEND"
else
    record FAIL TZ-S02 "frontend is not reachable or does not serve version $EXPECTED_FRONTEND"
fi
if curl -fsS --max-time 5 "$FRONTEND_URL/config.js" 2> /dev/null | grep -q 'consoleUrl'; then
    record PASS TZ-S02 "config.js is present and names a console"
else
    record FAIL TZ-S02 "config.js is missing or has no consoleUrl"
fi

if retry 6 page_reachable "$CONSOLE_URL"; then
    record PASS TZ-S03 "web console answers with HTTP 200"
else
    record FAIL TZ-S03 "web console is not reachable at $CONSOLE_URL"
fi

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    {
        echo "#### Smoke tests"
        echo "| Result | Test goal | Check |"
        echo "|---|---|---|"
        printf '%s' "$report"
    } >> "$GITHUB_STEP_SUMMARY"
fi

if [ "$failures" -gt 0 ]; then
    echo "::error::$failures smoke test(s) failed."
    exit 1
fi
echo "All smoke tests passed."
