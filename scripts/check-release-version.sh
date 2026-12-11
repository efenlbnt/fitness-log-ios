#!/usr/bin/env bash
# Sürüm tag'i (ör. v1.0.0) project.yml'deki MARKETING_VERSION ile aynı mı? Değilse hata verir.
# Kullanım: scripts/check-release-version.sh <tag> [project.yml]
set -euo pipefail

tag="${1:?usage: $0 <tag> [project.yml]}"
project="${2:-project.yml}"

versions=$(sed -nE 's/^[[:space:]]*MARKETING_VERSION:[[:space:]]*"?([^"[:space:]]+)"?[[:space:]]*$/\1/p' "$project")
if [ "$(printf '%s\n' "$versions" | grep -c .)" -ne 1 ]; then
  echo "::error::Expected exactly one MARKETING_VERSION in $project, found: ${versions:-none}" >&2
  exit 1
fi

if [ "$tag" != "v$versions" ]; then
  echo "::error::Tag $tag does not match MARKETING_VERSION $versions in $project (expected v$versions)" >&2
  exit 1
fi
echo "Tag $tag matches MARKETING_VERSION $versions"
