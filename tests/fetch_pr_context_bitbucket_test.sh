#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

run_bitbucket_success() {
  local tdir="$TMP_ROOT/bitbucket_success"
  mkdir -p "$tdir"
  local details="$tdir/details.txt"
  local changes="$tdir/changes.diff"
  local stderr_log="$tdir/stderr.log"

  MOCK_PROVIDER=bitbucket MOCK_SCENARIO=bitbucket_success_followed_redirect PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_pr_context_bitbucket.sh" \
      --token token \
      --repo-full-name "ws/repo" \
      --pr-id 1 \
      --details-file "$details" \
      --changes-file "$changes" \
    2>"$stderr_log"

  assert_contains "$details" "Title: BB PR" &&
    assert_contains "$details" "Description: BB Desc" &&
    assert_contains "$changes" "diff --git" &&
    ! grep -Fq "WARNING:" "$stderr_log"
}

run_bitbucket_placeholder_fallback() {
  local tdir="$TMP_ROOT/bitbucket_fallback"
  mkdir -p "$tdir"
  local details="$tdir/details.txt"
  local changes="$tdir/changes.diff"
  local stderr_log="$tdir/stderr.log"

  MOCK_PROVIDER=bitbucket MOCK_SCENARIO=bitbucket_diff_unavailable PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_pr_context_bitbucket.sh" \
      --token token \
      --repo-full-name "ws/repo" \
      --pr-id 1 \
      --details-file "$details" \
      --changes-file "$changes" \
    2>"$stderr_log"

  assert_contains "$details" "Title: BB PR" &&
    assert_contains "$details" "Description: BB Desc" &&
    assert_contains "$changes" "Diff unavailable: too large or not provided by API." &&
    assert_contains "$stderr_log" "WARNING: Diff API unavailable (http_status=502)."
}

run_bitbucket_metadata_not_found() {
  local tdir="$TMP_ROOT/bitbucket_metadata_not_found"
  mkdir -p "$tdir"
  local stderr_log="$tdir/stderr.log"

  if MOCK_PROVIDER=bitbucket MOCK_SCENARIO=bitbucket_metadata_not_found PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_pr_context_bitbucket.sh" \
      --token token \
      --repo-full-name "ws/repo" \
      --pr-id 1 \
      --changes-file "$tdir/changes.diff" \
    >"$stderr_log" 2>&1; then
    return 1
  fi

  assert_contains "$stderr_log" "Error: Failed to fetch pull request metadata. HTTP status: 404"
}

main() {
  run_test "bitbucket_success" run_bitbucket_success
  run_test "bitbucket_placeholder_fallback" run_bitbucket_placeholder_fallback
  run_test "bitbucket_metadata_not_found" run_bitbucket_metadata_not_found
  print_summary
  [ "$fail_count" -eq 0 ]
}

main "$@"
