#!/usr/bin/env bash
# Proves that the frontend served by an environment is the release archive: every file of the
# unpacked archive (except config.js, which belongs to the infrastructure) is requested from
# the environment and compared byte by byte. Read-only.
# Usage: scripts/compare-frontend.sh <unpacked-archive-dir> <frontend-url>
set -uo pipefail

DIR="${1:?usage: compare-frontend.sh <dir> <frontend-url>}"
URL="${2:?usage: compare-frontend.sh <dir> <frontend-url>}"
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

differing=0
checked=0
while IFS= read -r -d '' file; do
    rel="${file#"$DIR"/}"
    [ "$rel" = "config.js" ] && continue
    checked=$((checked + 1))
    if ! curl -fsS --max-time 10 "$URL/$rel" -o "$tmp" 2> /dev/null || ! cmp -s "$file" "$tmp"; then
        echo "DIFFERS: $rel"
        differing=$((differing + 1))
    fi
done < <(find "$DIR" -type f -print0)

echo "$checked file(s) compared with $URL, $differing differ."
[ "$checked" -gt 0 ] && [ "$differing" -eq 0 ]
