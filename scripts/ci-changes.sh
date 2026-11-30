#!/usr/bin/env bash
# Did a push or a pull request change the libraries, or only their documentation?
#
#   scripts/ci-changes.sh <base sha> <head sha>
#
# Prints `library=true` or `library=false`, for $GITHUB_OUTPUT. CI and CodeQL run the heavy checks
# (the native SDK builds, the Kotlin and Swift scans) only for `true`. When in doubt it says
# `true`: a missing or all-zero base, a failed diff, or any file that isn't documentation.
set -uo pipefail

base=${1:-}
head=${2:-}

# Documentation: the site, the samples it embeds, the agent skills and their Claude Code
# marketplace, Markdown at the root, the packages' READMEs, changelogs and licenses, and the docs
# workflow. Not the packages' other Markdown: etc/expo-arcgis.api.md is the public API report,
# which CI checks.
docs='^(docs/|example/|skills/|\.claude-plugin/|[^/]+\.md$|LICENSE$|packages/[^/]+/(README\.md|CHANGELOG\.md|LICENSE)$|\.github/workflows/docs\.yml$)'

if [[ -z $base || -z $head || $base =~ ^0+$ ]] || ! files=$(git diff --name-only "$base...$head"); then
  echo "library=true"
  exit 0
fi

if grep -qvE "$docs" <<<"$files"; then
  echo "library=true"
else
  echo "library=false"
fi
