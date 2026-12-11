#!/usr/bin/env bash
# CHANGELOG.md'den bir sürümün bölümünü ("## [1.0.0] ..." başlığından sonraki "## [" başlığına ya da bağlantı
# tanımlarına kadar) stdout'a yazar. Bölüm yoksa ya da boşsa hata verir.
# Kullanım: scripts/extract-release-notes.sh <version> [CHANGELOG.md]
set -euo pipefail

version="${1:?usage: $0 <version> [CHANGELOG.md]}"
changelog="${2:-CHANGELOG.md}"

notes=$(awk -v version="$version" '
  index($0, "## [" version "]") == 1 { found = 1; next }
  found && (/^## \[/ || /^\[.*\]: /) { exit }
  found { print }
' "$changelog" | sed -e '/./,$!d')  # baştaki boş satırlar; sondakileri $(...) siler

if [ -z "$notes" ]; then
  echo "::error::No non-empty '## [$version]' section in $changelog" >&2
  exit 1
fi
printf '%s\n' "$notes"
