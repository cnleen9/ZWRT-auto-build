#!/usr/bin/env bash
set -euo pipefail

REPO="${GH_REPO:-${GITHUB_REPOSITORY:?GH_REPO or GITHUB_REPOSITORY is required}}"
KEEP_DAYS="${KEEP_DAYS:-3}"
KEEP_TAG="${KEEP_TAG:-}"

if ! [[ "${KEEP_DAYS}" =~ ^[0-9]+$ ]] || [ "${KEEP_DAYS}" -lt 1 ]; then
  echo "::error::KEEP_DAYS must be a positive integer"
  exit 1
fi

cutoff=$(date -u -d "${KEEP_DAYS} days ago" +%s)
releases_json=$(gh release list --repo "${REPO}" --limit 100 --json tagName,createdAt)

deleted=0
while IFS=$'\t' read -r tag created_at; do
  [ -z "${tag:-}" ] && continue
  [ -n "${KEEP_TAG}" ] && [ "${tag}" = "${KEEP_TAG}" ] && continue
  created_ts=$(date -u -d "${created_at}" +%s)
  if (( created_ts < cutoff )); then
    echo "Deleting release ${tag} (created ${created_at}, older than ${KEEP_DAYS} days)"
    if gh release delete "${tag}" --repo "${REPO}" --yes --cleanup-tag; then
      deleted=$((deleted + 1))
    else
      echo "::warning::Failed to delete release ${tag}"
    fi
  fi
done < <(jq -r '.[] | [.tagName, .createdAt] | @tsv' <<< "${releases_json}")

echo "Deleted ${deleted} release(s) older than ${KEEP_DAYS} days."
