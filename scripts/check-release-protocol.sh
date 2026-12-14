#!/usr/bin/env bash
# Checks the acceptance protocol of a release before it may go to prod.
# The protocol is docs/abnahme/<version>.md on main (format: docs/abnahme/TEMPLATE.md).
#
# Usage: scripts/check-release-protocol.sh <version> <promotion|rollback> [ref]
#   ref defaults to origin/main (needs the checkout with fetch-depth: 0)
#
# Rules (Testkonzept, Abschnitte 10 bis 12):
#   - the protocol exists
#   - "Entscheid:" is "freigegeben" or "freigegeben mit Auflagen" (rejected releases never go to
#     prod, not even by hand and not as a rollback target)
#   - "Widerruf:" is empty (a release that was rolled back away from is withdrawn)
#   - promotion only: the acceptance ("Abnahmedatum:") is at most MAX_AGE_DAYS old (default 7)
# Output: key=value lines (decision, date) for $GITHUB_OUTPUT; errors as ::error:: on stderr.
set -uo pipefail

VERSION="${1:?usage: check-release-protocol.sh <version> <promotion|rollback> [ref]}"
MODE="${2:?mode must be promotion or rollback}"
REF="${3:-origin/main}"
MAX_AGE_DAYS="${MAX_AGE_DAYS:-7}"
FILE="docs/abnahme/$VERSION.md"

fail() { echo "::error::$1" >&2; exit 1; }

case "$MODE" in promotion | rollback) ;; *) fail "mode must be promotion or rollback, got '$MODE'" ;; esac

protocol=$(git show "$REF:$FILE" 2> /dev/null) \
    || fail "No acceptance protocol: $FILE does not exist on $REF. A release without an approved protocol does not go to prod."

field() { # key -> value of the first line "Key: value", trimmed
    printf '%s\n' "$protocol" | sed -n "s/^$1:[[:space:]]*//p" | head -n 1 | sed 's/[[:space:]]*$//'
}

decision=$(field Entscheid | tr '[:upper:]' '[:lower:]')
date_text=$(field Abnahmedatum)
revoked=$(field Widerruf)

case "$decision" in
    "freigegeben" | "freigegeben mit auflagen") ;;
    "") fail "$FILE has no line 'Entscheid: ...'." ;;
    *) fail "Release $VERSION is not approved: the protocol says 'Entscheid: $decision'. Rejected releases do not reach prod." ;;
esac

case "$revoked" in
    "" | "-" | "–" | "keiner" | "keine") ;;
    *) fail "Release $VERSION was withdrawn: 'Widerruf: $revoked'. It must not be promoted or used as a rollback target." ;;
esac

if [ "$MODE" = promotion ]; then
    [[ "$date_text" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || fail "$FILE has no valid line 'Abnahmedatum: JJJJ-MM-TT'."
    accepted=$(date -u -d "$date_text" +%s 2> /dev/null) || fail "Abnahmedatum '$date_text' is not a date."
    today=$(date -u -d "$(date -u +%F)" +%s)
    age=$(((today - accepted) / 86400))
    if [ "$age" -gt "$MAX_AGE_DAYS" ]; then
        fail "The acceptance of $VERSION is $age days old (limit $MAX_AGE_DAYS). Repeat the acceptance and update 'Abnahmedatum' in $FILE."
    fi
    if [ "$age" -lt 0 ]; then fail "Abnahmedatum $date_text is in the future."; fi
fi

echo "decision=$decision"
echo "date=$date_text"
