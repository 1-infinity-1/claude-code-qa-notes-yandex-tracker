#!/usr/bin/env bash
set -euo pipefail

# Publish QA NOTES as a comment to a Yandex Tracker issue.
# Usage: post_qa_notes.sh [path/to/qa-notes.md]
# Default path: .claude/state/qa-notes.md (relative to cwd).
#
# Environment:
#   TRACKER_TOKEN       (required) OAuth token for Yandex Tracker.
#   TRACKER_ORG_ID      (required) Organization ID.
#   TRACKER_ORG_HEADER  (optional) Header name for org ID. Default: X-Org-ID.
#
# The issue key is taken from the current git branch name and must match
# ^[A-Z]+-[0-9]+$ (e.g. LOYAL-528).

readonly DEFAULT_FILE=".claude/state/qa-notes.md"
readonly TRACKER_API="https://api.tracker.yandex.net/v3/issues"
readonly TRACKER_WEB="https://tracker.yandex.ru"

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "required command not found: $1"
}

require_cmd git
require_cmd curl
require_cmd jq

file="${1:-$DEFAULT_FILE}"
[[ -f "$file" ]] || die "QA NOTES file not found: $file"
[[ -s "$file" ]] || die "QA NOTES file is empty: $file"

if ! branch="$(git rev-parse --abbrev-ref HEAD 2>/dev/null)"; then
  die "not inside a git repository — cannot determine issue key"
fi

if [[ ! "$branch" =~ ^[A-Z]+-[0-9]+$ ]]; then
  die "branch name '$branch' does not match issue key format ^[A-Z]+-[0-9]+\$ (expected like LOYAL-528)"
fi

issue_key="$branch"

if [[ -z "${TRACKER_TOKEN:-}" ]]; then
  die "TRACKER_TOKEN is not set. Export your Yandex Tracker OAuth token: export TRACKER_TOKEN=..."
fi
if [[ -z "${TRACKER_ORG_ID:-}" ]]; then
  die "TRACKER_ORG_ID is not set. Export your organization ID: export TRACKER_ORG_ID=..."
fi
org_header="${TRACKER_ORG_HEADER:-X-Org-ID}"

body_file="$(mktemp -t qa_notes_resp.XXXXXX)"
header_file="$(mktemp -t qa_notes_hdr.XXXXXX)"
chmod 600 "$header_file"
trap 'rm -f "$body_file" "$header_file"' EXIT

# Pass auth headers via file so the OAuth token does not appear in argv (visible in `ps`).
{
  printf 'Authorization: OAuth %s\n' "$TRACKER_TOKEN"
  printf '%s: %s\n' "$org_header" "$TRACKER_ORG_ID"
} > "$header_file"

payload="$(jq -n --rawfile text "$file" '{text: $text, markupType: "md"}')"

http_code="$(
  curl -sS \
    --max-time 30 \
    -o "$body_file" \
    -w '%{http_code}' \
    -X POST \
    -H "@$header_file" \
    -H 'Content-Type: application/json' \
    --data-binary "$payload" \
    "${TRACKER_API}/${issue_key}/comments"
)" || die "curl failed while posting to Yandex Tracker"

if [[ "$http_code" =~ ^2[0-9][0-9]$ ]]; then
  printf 'QA NOTES successfully posted to %s/%s\n' "$TRACKER_WEB" "$issue_key"
  exit 0
fi

printf 'error: Yandex Tracker returned HTTP %s\n' "$http_code" >&2
if jq -e . "$body_file" >/dev/null 2>&1; then
  jq . "$body_file" >&2
else
  cat "$body_file" >&2
  printf '\n' >&2
fi
exit 1
