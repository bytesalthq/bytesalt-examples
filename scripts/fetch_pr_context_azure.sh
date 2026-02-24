#!/usr/bin/env bash
set -euo pipefail

KEEP_BYTES="50000"
DETAILS_FILE="pull_request_details.txt"
CHANGES_FILE="pull_request_changes.diff"
API_VERSION="7.1"
SYSTEM_ACCESSTOKEN=""
SYSTEM_PULLREQUEST_PULLREQUESTID=""
SYSTEM_TEAMFOUNDATIONCOLLECTIONURI=""
SYSTEM_TEAMPROJECT=""
BUILD_REPOSITORY_ID=""

usage() {
  cat <<'EOF'
Usage:
  fetch_pr_context_azure.sh --access-token <token> --pr-id <id> --collection-uri <uri> --team-project <name> --repository-id <id> [options]

Options:
  --api-version <version>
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
    -u ":$SYSTEM_ACCESSTOKEN" \
    -o "$output_file" \
    -w "%{http_code}" \
    "$url"
}

require_cmd curl
require_cmd jq

while [ "$#" -gt 0 ]; do
  case "$1" in
    --access-token)
      SYSTEM_ACCESSTOKEN="$2"
      shift 2
      ;;
    --pr-id)
      SYSTEM_PULLREQUEST_PULLREQUESTID="$2"
      shift 2
      ;;
    --collection-uri)
      SYSTEM_TEAMFOUNDATIONCOLLECTIONURI="$2"
      shift 2
      ;;
    --team-project)
      SYSTEM_TEAMPROJECT="$2"
      shift 2
      ;;
    --repository-id)
      BUILD_REPOSITORY_ID="$2"
      shift 2
      ;;
    --api-version)
      API_VERSION="$2"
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

if [ -z "$SYSTEM_ACCESSTOKEN" ] || [ -z "$SYSTEM_PULLREQUEST_PULLREQUESTID" ] || [ -z "$SYSTEM_TEAMFOUNDATIONCOLLECTIONURI" ] || [ -z "$SYSTEM_TEAMPROJECT" ] || [ -z "$BUILD_REPOSITORY_ID" ]; then
  echo "Error: --access-token, --pr-id, --collection-uri, --team-project, and --repository-id are required."
  usage
  exit 1
fi

PR_API_BASE="${SYSTEM_TEAMFOUNDATIONCOLLECTIONURI}${SYSTEM_TEAMPROJECT}/_apis/git/repositories/${BUILD_REPOSITORY_ID}/pullRequests/${SYSTEM_PULLREQUEST_PULLREQUESTID}"
META_FILE="$(mktemp)"
WORK_CHANGES_FILE="$(mktemp)"
ITERATIONS_FILE="$(mktemp)"
CHANGES_FILE_RAW="$(mktemp)"
trap 'rm -f "$META_FILE" "$WORK_CHANGES_FILE" "$ITERATIONS_FILE" "$CHANGES_FILE_RAW"' EXIT

meta_status="$(fetch_http "$META_FILE" "${PR_API_BASE}?api-version=${API_VERSION}")"
if [[ ! "$meta_status" =~ ^2 ]]; then
  echo "Error: Failed to fetch pull request metadata. HTTP status: $meta_status"
  cat "$META_FILE"
  exit 1
fi

{
  echo "Title: $(jq -r '.title // ""' "$META_FILE")"
  echo "Description: $(jq -r '.description // ""' "$META_FILE")"
} > "$DETAILS_FILE"

changes_built=false
iterations_status="$(fetch_http "$ITERATIONS_FILE" "${PR_API_BASE}/iterations?api-version=${API_VERSION}")"
if [[ "$iterations_status" =~ ^2 ]]; then
  iteration_id="$(jq -r '.value[-1].id // empty' "$ITERATIONS_FILE")"
  if [ -n "$iteration_id" ]; then
    changes_status="$(fetch_http "$CHANGES_FILE_RAW" "${PR_API_BASE}/iterations/${iteration_id}/changes?\$top=200&api-version=${API_VERSION}")"
    if [[ "$changes_status" =~ ^2 ]]; then
      if jq -e '.changeEntries | type == "array"' "$CHANGES_FILE_RAW" >/dev/null 2>&1; then
        {
          echo "Changed files:"
          jq -r '.changeEntries[] | "- \(.changeType // "edit"): \(.item.path // "unknown")"' "$CHANGES_FILE_RAW"
        } > "$WORK_CHANGES_FILE"
        changes_built=true
      else
        warn "Azure changes response did not contain a changeEntries array."
      fi
    else
      warn "Azure changes API unavailable (http_status=$changes_status)."
    fi
  else
    warn "Azure iterations API returned no iteration id."
  fi
else
  warn "Azure iterations API unavailable (http_status=$iterations_status)."
fi

if [ "$changes_built" = false ]; then
  echo "Diff unavailable: too large or not provided by API." > "$WORK_CHANGES_FILE"
fi

cap_to_context_limit "$WORK_CHANGES_FILE" "$CHANGES_FILE"
