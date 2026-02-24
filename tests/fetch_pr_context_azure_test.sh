#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

run_azure_changes_success() {
  local tdir="$TMP_ROOT/azure_success"
  mkdir -p "$tdir"
  local details="$tdir/details.txt"
  local changes="$tdir/changes.diff"
  local stderr_log="$tdir/stderr.log"

  MOCK_PROVIDER=azure MOCK_SCENARIO=azure_changes_success PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_pr_context_azure.sh" \
      --access-token token \
      --pr-id 1 \
      --collection-uri "https://dev.azure.com/org/" \
      --team-project "proj" \
      --repository-id "repo-id" \
      --details-file "$details" \
      --changes-file "$changes" \
    2>"$stderr_log"

  assert_contains "$details" "Title: AZ PR" &&
    assert_contains "$details" "Description: AZ Desc" &&
    assert_contains "$changes" "Changed files:" &&
    assert_contains "$changes" "- edit: /src/app.js" &&
    assert_contains "$changes" "- add: /README.md" &&
    ! grep -Fq "WARNING: Diff API unavailable" "$stderr_log"
}

run_azure_placeholder_output() {
  local tdir="$TMP_ROOT/azure_placeholder"
  mkdir -p "$tdir"
  local details="$tdir/details.txt"
  local changes="$tdir/changes.diff"
  local stderr_log="$tdir/stderr.log"

  MOCK_PROVIDER=azure MOCK_SCENARIO=azure_metadata PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_pr_context_azure.sh" \
      --access-token token \
      --pr-id 1 \
      --collection-uri "https://dev.azure.com/org/" \
      --team-project "proj" \
      --repository-id "repo-id" \
      --details-file "$details" \
      --changes-file "$changes" \
    2>"$stderr_log"

  assert_contains "$details" "Title: AZ PR" &&
    assert_contains "$details" "Description: AZ Desc" &&
    assert_contains "$changes" "Diff unavailable: too large or not provided by API." &&
    assert_contains "$stderr_log" "WARNING: Azure iterations API unavailable (http_status=500)."
}

run_azure_metadata_not_found() {
  local tdir="$TMP_ROOT/azure_metadata_not_found"
  mkdir -p "$tdir"
  local stderr_log="$tdir/stderr.log"

  if MOCK_PROVIDER=azure MOCK_SCENARIO=azure_metadata_not_found PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_pr_context_azure.sh" \
      --access-token token \
      --pr-id 1 \
      --collection-uri "https://dev.azure.com/org/" \
      --team-project "proj" \
      --repository-id "repo-id" \
      --changes-file "$tdir/changes.diff" \
    >"$stderr_log" 2>&1; then
    return 1
  fi

  assert_contains "$stderr_log" "Error: Failed to fetch pull request metadata. HTTP status: 404"
}

main() {
  run_test "azure_changes_success" run_azure_changes_success
  run_test "azure_placeholder_output" run_azure_placeholder_output
  run_test "azure_metadata_not_found" run_azure_metadata_not_found
  print_summary
  [ "$fail_count" -eq 0 ]
}

main "$@"
