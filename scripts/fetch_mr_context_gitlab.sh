#!/usr/bin/env bash
set -euo pipefail

KEEP_BYTES="50000"
DETAILS_FILE="merge_request_details.txt"
CHANGES_FILE="merge_request_changes.diff"
TOKEN=""
AUTH_MODE="private-token"
CI_API_V4_URL=""
CI_PROJECT_ID=""
CI_MERGE_REQUEST_IID=""

usage() {
  cat <<'EOF'
Usage:
  fetch_mr_context_gitlab.sh --token <token> --api-v4-url <url> --project-id <id> --mr-iid <iid> [options]

Options:
  --auth-mode <job-token|private-token|bearer>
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
  local auth_header=""

  case "$AUTH_MODE" in
    job-token)
      auth_header="JOB-TOKEN: $TOKEN"
      ;;
    private-token)
      auth_header="PRIVATE-TOKEN: $TOKEN"
      ;;
    bearer)
      auth_header="Authorization: Bearer $TOKEN"
      ;;
    *)
      echo "Error: Unsupported --auth-mode '$AUTH_MODE'. Use job-token, private-token, or bearer."
      exit 1
      ;;
  esac

  curl -sS -L \
    --header "$auth_header" \
    -o "$output_file" \
    -w "%{http_code}" \
    "$url"
}

require_cmd curl
require_cmd jq

while [ "$#" -gt 0 ]; do
  case "$1" in
    --token)
      TOKEN="$2"
      shift 2
      ;;
    --auth-mode)
      AUTH_MODE="$2"
      shift 2
      ;;
    --api-v4-url)
      CI_API_V4_URL="$2"
      shift 2
      ;;
    --project-id)
      CI_PROJECT_ID="$2"
      shift 2
      ;;
    --mr-iid)
      CI_MERGE_REQUEST_IID="$2"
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

if [ -z "$TOKEN" ] || [ -z "$CI_API_V4_URL" ] || [ -z "$CI_PROJECT_ID" ] || [ -z "$CI_MERGE_REQUEST_IID" ]; then
  echo "Error: --token, --api-v4-url, --project-id, and --mr-iid are required."
  usage
  exit 1
fi

MR_API_BASE="$CI_API_V4_URL/projects/$CI_PROJECT_ID/merge_requests/$CI_MERGE_REQUEST_IID"
META_FILE="$(mktemp)"
WORK_CHANGES_FILE="$(mktemp)"
trap 'rm -f "$META_FILE" "$WORK_CHANGES_FILE"' EXIT

meta_status="$(fetch_http "$META_FILE" "$MR_API_BASE")"
if [[ ! "$meta_status" =~ ^2 ]]; then
  echo "Error: Failed to fetch merge request metadata. HTTP status: $meta_status"
  cat "$META_FILE"
  exit 1
fi

{
  echo "Title: $(jq -r '.title // ""' "$META_FILE")"
  echo "Description: $(jq -r '.description // ""' "$META_FILE")"
} > "$DETAILS_FILE"

diff_status="$(fetch_http "$WORK_CHANGES_FILE" "$MR_API_BASE/raw_diffs")"
if [[ "$diff_status" =~ ^2 ]]; then
  cap_to_context_limit "$WORK_CHANGES_FILE" "$CHANGES_FILE"
  exit 0
fi

warn "Diff API unavailable (http_status=$diff_status)."
echo "Diff unavailable: too large or not provided by API." > "$CHANGES_FILE"
