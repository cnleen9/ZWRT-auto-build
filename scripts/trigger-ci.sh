#!/usr/bin/env bash
set -euo pipefail

: "${GITHUB_TOKEN:?请先设置 GITHUB_TOKEN 环境变量}"
REPO="${GITHUB_REPO:-cnleen9/ZWRT-auto-build}"
REF="${GITHUB_REF_NAME:-master}"

for workflow in build-zx279133.yml build-zx279132.yml build-zx279128s.yml; do
  echo "dispatching ${workflow} on ${REPO}@${REF}"
  curl -fsS -X POST \
    -H "Authorization: Bearer ${GITHUB_TOKEN}" \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    -H "User-Agent: ZWRT-auto-build-trigger" \
    "https://api.github.com/repos/${REPO}/actions/workflows/${workflow}/dispatches" \
    -d "{\"ref\":\"${REF}\"}"
done
