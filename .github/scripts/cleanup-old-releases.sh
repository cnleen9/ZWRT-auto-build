#!/usr/bin/env bash
set -euo pipefail

REPO="${GH_REPO:-${GITHUB_REPOSITORY:?GH_REPO or GITHUB_REPOSITORY is required}}"
KEEP_DAYS="${KEEP_DAYS:-3}"
KEEP_TAG="${KEEP_TAG:-}"

cutoff=$(date -u -d "${KEEP_DAYS} days ago" +%s)
deleted=0

while IFS=$'\t' read -r id tag created_at draft; do
  [ -z "${id:-}" ] && continue
  [ -n "${KEEP_TAG}" ] && [ "${tag}" = "${KEEP_TAG}" ] && continue
  created_ts=$(date -u -d "${created_at}" +%s)
  if (( created_ts < cutoff )); then
    echo "Deleting release ${tag} (id=${id}, created=${created_at})"
    if gh api -X DELETE "repos/${REPO}/releases/${id}" >/dev/null; then
      if [ "${draft}" != "true" ]; then
        gh api -X DELETE "repos/${REPO}/git/refs/tags/${tag}" >/dev/null 2>&1 \
          || echo "::warning::Release ${tag} deleted, but failed to delete tag"
      fi
      deleted=$((deleted + 1))
    else
      echo "::warning::Failed to delete release ${tag} (id=${id})"
    fi
  fi
done < <(gh api --paginate "repos/${REPO}/releases?per_page=100" \
  --jq '.[] | [.id, .tag_name, .created_at, .draft] | @tsv')

echo "Deleted ${deleted} release(s) older than ${KEEP_DAYS} days."
