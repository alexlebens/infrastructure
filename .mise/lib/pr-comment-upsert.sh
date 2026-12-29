#!/usr/bin/env bash
# Sourceable helper — upserts a GitLab MR note identified by a unique HTML tag.
#
# Expected variables (set before calling):
#   GITLAB_TOKEN    — GitLab API token (PRIVATE-TOKEN)
#   MR_IID          — Merge request IID (defaults to CI_MERGE_REQUEST_IID)
#   GITLAB_API_URL  — GitLab API v4 base URL (defaults to CI_API_V4_URL)
#   PROJECT_ID      — GitLab project ID or URL-encoded path (defaults to CI_PROJECT_ID)
#
# Usage:
#   source "${REPO_ROOT}/.mise/lib/pr-comment-upsert.sh"
#   upsert_pr_comment "<tag>" "<body>"

upsert_pr_comment() {
  local TAG="$1"
  local BODY="$2"
  local TOKEN="${GITLAB_TOKEN:-}"
  local IID="${MR_IID:-${CI_MERGE_REQUEST_IID:-}}"
  local API_URL="${GITLAB_API_URL:-${CI_API_V4_URL:-https://gitlab.alexlebens.dev/api/v4}}"
  local PID="${PROJECT_ID:-${CI_PROJECT_ID:-}}"
  local NOTES_URL="${API_URL%/}/projects/${PID}/merge_requests/${IID}/notes"

  local EXISTING_NOTE_ID
  EXISTING_NOTE_ID=$(curl -s -H "PRIVATE-TOKEN: ${TOKEN}" "${NOTES_URL}?per_page=100" \
    | jq -r --arg tag "${TAG}" 'if type == "array" then .[] | select((.body? // "") | contains($tag)) | .id else empty end' 2>/dev/null | head -n 1 || true)

  local HTTP_CODE RESP_BODY
  if [ -n "${EXISTING_NOTE_ID}" ] && [ "${EXISTING_NOTE_ID}" != "null" ]; then
    echo ">> Updating existing MR comment #${EXISTING_NOTE_ID} ..."
    RESP_BODY=$(curl -s -w "\n%{http_code}" -X PUT "${NOTES_URL}/${EXISTING_NOTE_ID}" \
      -H "PRIVATE-TOKEN: ${TOKEN}" \
      -H "Content-Type: application/json" \
      -d "$(jq -n --arg body "${BODY}" '{body: $body}')")
    HTTP_CODE=$(tail -n1 <<< "${RESP_BODY}")
    if [ "${HTTP_CODE}" != "200" ] && [ "${HTTP_CODE}" != "201" ]; then
      echo ">> Warning: Failed to update MR comment (HTTP ${HTTP_CODE}):" >&2
      sed '$d' <<< "${RESP_BODY}" >&2
    fi
  else
    echo ">> Creating new MR comment ..."
    RESP_BODY=$(curl -s -w "\n%{http_code}" -X POST "${NOTES_URL}" \
      -H "PRIVATE-TOKEN: ${TOKEN}" \
      -H "Content-Type: application/json" \
      -d "$(jq -n --arg body "${BODY}" '{body: $body}')")
    HTTP_CODE=$(tail -n1 <<< "${RESP_BODY}")
    if [ "${HTTP_CODE}" != "200" ] && [ "${HTTP_CODE}" != "201" ]; then
      echo ">> Warning: Failed to create MR comment (HTTP ${HTTP_CODE}):" >&2
      sed '$d' <<< "${RESP_BODY}" >&2
    fi
  fi
}
