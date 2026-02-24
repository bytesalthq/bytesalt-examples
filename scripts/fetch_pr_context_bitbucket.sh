#!/usr/bin/env bash
set -euo pipefail

KEEP_BYTES="50000"
DETAILS_FILE="pull_request_details.txt"
CHANGES_FILE="pull_request_changes.diff"
BITBUCKET_TOKEN=""
BITBUCKET_REPO_FULL_NAME=""
BITBUCKET_PR_ID=""

usage() {
  cat <<'EOF'
Usage:
  fetch_pr_context_bitbucket.sh --token <token> --repo-full-name <workspace/repo> --pr-id <id> [options]

Options:
  --details-file <path>
  --changes-file <path>
  --keep-bytes <n>
EOF
}

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Error: Required command not found: $1"
    exit 1
  fi
}

warn() {
  echo "WARNING: $*" >&2
}

cap_to_context_limit() {
  local input_file="$1"
  local output_file="$2"
  local original_bytes
  original_bytes=$(wc -c < "$input_file")

  if [ "$original_bytes" -gt "$KEEP_BYTES" ]; then
    {
      echo "TRUNCATED_DIFF: true"
      echo "REASON: context_limit_exceeded"
      echo "ORIGINAL_BYTES: $original_bytes"
      echo "KEPT_BYTES: $KEEP_BYTES"
      echo
      head -c "$KEEP_BYTES" "$input_file"
    } > "$output_file"
    warn "Changes context truncated (reason=context_limit_exceeded, original_bytes=$original_bytes, kept_bytes=$KEEP_BYTES)."
  else
    cp "$input_file" "$output_file"
  fi
}

fetch_http() {
  local output_file="$1"
  local url="$2"

  curl -sS -L \
    -H "Authorization: Bearer $BITBUCKET_TOKEN" \
    -o "$output_file" \
    -w "%{http_code}" \
    "$url"
}

require_cmd curl
require_cmd jq

while [ "$#" -gt 0 ]; do
  case "$1" in
    --token)
      BITBUCKET_TOKEN="$2"
      shift 2
      ;;
    --repo-full-name)
      BITBUCKET_REPO_FULL_NAME="$2"
      shift 2
      ;;
    --pr-id)
      BITBUCKET_PR_ID="$2"
      shift 2
      ;;
    --details-file)
      DETAILS_FILE="$2"
      shift 2
      ;;
    --changes-file)
      CHANGES_FILE="$2"
      shift 2
      ;;
    --keep-bytes)
      KEEP_BYTES="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: Unknown argument: $1"
      usage
      exit 1
      ;;
  esac
done

if [ -z "$BITBUCKET_TOKEN" ] || [ -z "$BITBUCKET_REPO_FULL_NAME" ] || [ -z "$BITBUCKET_PR_ID" ]; then
  echo "Error: --token, --repo-full-name, and --pr-id are required."
  usage
  exit 1
fi

PR_API_BASE="https://api.bitbucket.org/2.0/repositories/$BITBUCKET_REPO_FULL_NAME/pullrequests/$BITBUCKET_PR_ID"
META_FILE="$(mktemp)"
WORK_CHANGES_FILE="$(mktemp)"
trap 'rm -f "$META_FILE" "$WORK_CHANGES_FILE"' EXIT

meta_status="$(fetch_http "$META_FILE" "$PR_API_BASE")"
if [[ ! "$meta_status" =~ ^2 ]]; then
  echo "Error: Failed to fetch pull request metadata. HTTP status: $meta_status"
  cat "$META_FILE"
  exit 1
fi

{
  echo "Title: $(jq -r '.title // ""' "$META_FILE")"
  echo "Description: $(jq -r '.description // ""' "$META_FILE")"
} > "$DETAILS_FILE"

diff_status="$(fetch_http "$WORK_CHANGES_FILE" "$PR_API_BASE/diff")"
if [[ "$diff_status" =~ ^2 ]]; then
  cap_to_context_limit "$WORK_CHANGES_FILE" "$CHANGES_FILE"
  exit 0
fi

warn "Diff API unavailable (http_status=$diff_status)."
echo "Diff unavailable: too large or not provided by API." > "$CHANGES_FILE"
