#!/usr/bin/env bash
set -euo pipefail

REPO="${GH_REPO:-${GITHUB_REPOSITORY:?GH_REPO or GITHUB_REPOSITORY is required}}"
STATE_DIR="${STATE_DIR:-last-build-commit}"
KEEP_TAG="${KEEP_TAG:-}"

releases_json=$(gh release list --repo "${REPO}" --limit 100 --json tagName,createdAt)

declare -A keep=()
if [ -d "${STATE_DIR}" ]; then
  for state_file in "${STATE_DIR}"/*.txt; do
    [ -f "${state_file}" ] || continue
    slug=$(basename "${state_file}" .txt)
    latest=$(jq -r --arg prefix "zwrt-${slug}-" '
      [.[] | select(.tagName | startswith($prefix))]
      | sort_by(.createdAt)
      | reverse
      | .[0].tagName // empty
    ' <<< "${releases_json}")
    if [ -n "${latest}" ]; then
      keep["${latest}"]=1
    fi
  done
fi
if [ -n "${KEEP_TAG}" ]; then
  keep["${KEEP_TAG}"]=1
fi

deleted=0
while IFS= read -r tag; do
  [ -z "${tag}" ] && continue
  if [ -z "${keep[${tag}]:-}" ]; then
    echo "Deleting old release ${tag}"
    if gh release delete "${tag}" --repo "${REPO}" --yes --cleanup-tag; then
      deleted=$((deleted + 1))
    else
      echo "::warning::Failed to delete release ${tag}"
    fi
  fi
done < <(jq -r '.[].tagName' <<< "${releases_json}")

echo "Kept ${#keep[@]} release(s); deleted ${deleted} old release(s)."
