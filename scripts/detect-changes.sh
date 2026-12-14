#!/usr/bin/env bash
# Decides whether ONE part of TicTacTest (backend or frontend) changed between the version that
# currently runs in an environment and the version that is about to be deployed there.
#
# Usage:  scripts/detect-changes.sh <backend|frontend> <running-version|none> <target-version>
#         scripts/detect-changes.sh backend 1.2.0 1.3.0      (versions without the leading v)
# Output: "true" or "false" on stdout; the reason on stderr.
# Needs the tags v<running-version> and v<target-version> (checkout with fetch-depth: 0).
#
# Why compare against the version RUNNING IN THAT ENVIRONMENT and not against the previous tag:
# staging and prod run different versions. A release that skipped prod (rejected, or simply not
# promoted yet) must bring prod everything that changed since the version prod really runs.
# The comparison is between two tags and does not care whether one is an ancestor of the
# other, so it also works for a hotfix line (v1.2.1 against v1.2.0) and for a rollback.
#
# Path rules (which files belong to which part):
#   backend   src/main, build.gradle, settings.gradle, gradle.properties, gradle/, gradlew
#   frontend  frontend/
#   both      .github/workflows/release.yml and deploy.yml (they change HOW things are
#             deployed; redeploying everything is the only way to prove they still work)
#   neither   src/test (tests are not part of the jar), docs, CHANGELOG, other scripts, ...
set -euo pipefail

PART="${1:?usage: detect-changes.sh <backend|frontend> <running-version|none> <target-version>}"
RUNNING="${2:?missing running version (use 'none' if nothing runs there)}"
TARGET="${3:?missing target version}"

case "$PART" in backend | frontend) ;; *) echo "part must be backend or frontend, got '$PART'" >&2; exit 2 ;; esac

if [ "$RUNNING" = "none" ] || [ -z "$RUNNING" ]; then
    echo "$PART: nothing runs there yet, so everything is new" >&2
    echo true
    exit 0
fi
if ! git rev-parse -q --verify "refs/tags/v$RUNNING" > /dev/null; then
    echo "$PART: the running version v$RUNNING is not a tag of this repository, deploying to be safe" >&2
    echo true
    exit 0
fi
git rev-parse -q --verify "refs/tags/v$TARGET" > /dev/null || { echo "tag v$TARGET not found" >&2; exit 2; }

if [ "$RUNNING" = "$TARGET" ]; then
    echo "$PART: v$TARGET already runs there" >&2
    echo false
    exit 0
fi

changed=false
while IFS= read -r file; do
    case "$file" in
        src/test/*)
            ;; # tests are not part of the jar
        .github/workflows/release.yml | .github/workflows/deploy.yml)
            changed=true ;;
        src/* | build.gradle | settings.gradle | gradle.properties | gradlew | gradle/*)
            [ "$PART" = backend ] && changed=true ;;
        frontend/*)
            [ "$PART" = frontend ] && changed=true ;;
    esac
done < <(git diff --name-only "v$RUNNING" "v$TARGET")

echo "$PART: v$RUNNING -> v$TARGET changed=$changed" >&2
echo "$changed"
