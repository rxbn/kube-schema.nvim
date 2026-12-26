#!/usr/bin/env bash

set -euo pipefail

export LC_ALL=C
url=https://raw.githubusercontent.com/datreeio/CRDs-catalog/refs/heads/main/index.yaml

fetch_kinds() {
  curl -fsSL --connect-timeout 10 --max-time 60 "$url" |
    yq -er '.[].[] | [(.apiVersion // ""), (.kind // "")] | @tsv' - |
    awk -F '\t' '
      NF != 2 || $1 !~ /^[a-zA-Z0-9._\/-]+$/ || $2 !~ /^[a-zA-Z0-9._\/-]+$/ { exit 1 }
      { print tolower($1 ":" $2) }
      END { if (!NR) exit 1 }
    ' | sort -u
}

# A transient HTTP error can also arrive as a non-YAML response with status 200.
for attempt in 1 2 3; do
  if kinds=$(fetch_kinds); then
    break
  fi
  echo "Failed to download or parse CRD index (attempt $attempt/3)" >&2
  if (( attempt == 3 )); then
    exit 1
  fi
  sleep "$attempt"
done

# Output
echo "-- AUTOMATICALLY GENERATED"
echo "-- DO NOT EDIT"
echo "return {"
sed 's/.*/  "&",/' <<<"$kinds"
echo "}"
