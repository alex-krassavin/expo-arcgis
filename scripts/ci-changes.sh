#!/usr/bin/env bash
# What did a push or a pull request change, and so which checks does it need?
#
#   scripts/ci-changes.sh <base sha> <head sha>
#
# Prints two lines for $GITHUB_OUTPUT:
#   library=true|false  anything besides documentation: the typecheck, the package checks, and
#                       the JS typecheck + bundle in a fresh app on each Expo SDK (Linux only);
#   native=true|false   what the native builds compile: the Android and iOS builds on each SDK and
#                       the Kotlin and Swift CodeQL scans (the Mac jobs).
# When in doubt both are true: a missing or all-zero base, or a failed diff.
set -uo pipefail

base=${1:-}
head=${2:-}

# Documentation: the site, the samples it embeds, the agent skills and their Claude Code
# marketplace, Markdown at the root, the packages' READMEs, changelogs and licenses, and the docs
# workflow. Not the packages' other Markdown: etc/expo-arcgis.api.md is the public API report,
# which CI checks.
docs_re='^(docs/|example/|skills/|\.claude-plugin/|[^/]+\.md$|LICENSE$|packages/[^/]+/(README\.md|CHANGELOG\.md|LICENSE)$|\.github/workflows/docs\.yml$)'

# What the native builds compile or set up: the Kotlin and Swift (with build.gradle and the
# podspec), the config plugin that prebuild runs, the module config, and the harness that builds
# the apps. Changes to the JS source, package.json, the lockfile or other scripts don't change
# the native compile; the Linux jobs cover them.
native_re='^(packages/[^/]+/(android|ios|plugin)/|packages/[^/]+/(expo-module\.config\.json|app\.plugin\.js)$|scripts/native-harness\.js$)'

if [[ -z $base || -z $head || $base =~ ^0+$ ]] || ! files=$(git diff --name-only "$base...$head") ||
  ! fork=$(git merge-base "$base" "$head"); then
  echo "library=true"
  echo "native=true"
  exit 0
fi

# One top-level job of a workflow, as text: from its key to the next job's key.
job() { # <rev> <workflow> <job id>
  git show "$1:.github/workflows/$2" 2>/dev/null | awk -v key="  $3:" '
    $0 == key { on = 1; print; next }
    on && /^  [A-Za-z0-9_-]+:[[:space:]]*$/ { exit }
    on && /^[^[:space:]#]/ { exit }
    on { print }'
}

# A workflow change runs the native jobs only when it changes them.
native_jobs_changed() {
  local spec workflow id
  for spec in ci.yml:android ci.yml:ios codeql.yml:analyze-native; do
    workflow=${spec%%:*} id=${spec#*:}
    [[ "$(job "$fork" "$workflow" "$id")" == "$(job "$head" "$workflow" "$id")" ]] || return 0
  done
  return 1
}

library=false
native=false
grep -qvE "$docs_re" <<<"$files" && library=true
if grep -qE "$native_re" <<<"$files" ||
  { grep -qE '^\.github/workflows/(ci|codeql)\.yml$' <<<"$files" && native_jobs_changed; }; then
  native=true
fi

echo "library=$library"
echo "native=$native"
