#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

run_github_success() {
  local tdir="$TMP_ROOT/github_success"
  mkdir -p "$tdir"
  local details="$tdir/details.txt"
  local changes="$tdir/changes.diff"
  local stderr_log="$tdir/stderr.log"

  MOCK_PROVIDER=github MOCK_SCENARIO=github_success PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_pr_context_github.sh" \
      --token token \
      --pr-api-url "https://api.github.com/repos/o/r/pulls/1" \
      --details-file "$details" \
      --changes-file "$changes" \
    2>"$stderr_log"

  assert_contains "$details" "Title: GH PR" &&
    assert_contains "$details" "Description: GH Desc" &&
    assert_contains "$changes" "diff --git" &&
    ! grep -Fq "WARNING:" "$stderr_log"
}

run_github_unavailable_fallback() {
  local tdir="$TMP_ROOT/github_unavailable"
  mkdir -p "$tdir"
  local changes="$tdir/changes.diff"
  local stderr_log="$tdir/stderr.log"

  MOCK_PROVIDER=github MOCK_SCENARIO=github_diff_unavailable PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_pr_context_github.sh" \
      --token token \
      --pr-api-url "https://api.github.com/repos/o/r/pulls/1" \
      --changes-file "$changes" \
    2>"$stderr_log"

  assert_contains "$changes" "Diff unavailable: too large or not provided by API." &&
    assert_contains "$stderr_log" "WARNING: Diff API unavailable (http_status=406)."
}

run_github_truncation_warning() {
  local tdir="$TMP_ROOT/github_truncation"
  mkdir -p "$tdir"
  local changes="$tdir/changes.diff"
  local stderr_log="$tdir/stderr.log"

  MOCK_PROVIDER=github MOCK_SCENARIO=github_large_diff PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_pr_context_github.sh" \
      --token token \
      --pr-api-url "https://api.github.com/repos/o/r/pulls/1" \
      --changes-file "$changes" \
      --keep-bytes 20 \
    2>"$stderr_log"

  assert_contains "$changes" "TRUNCATED_DIFF: true" &&
    assert_contains "$changes" "KEPT_BYTES: 20" &&
    assert_contains "$stderr_log" "WARNING: Changes context truncated"
}

run_github_metadata_not_found() {
  local tdir="$TMP_ROOT/github_metadata_not_found"
  mkdir -p "$tdir"
  local stderr_log="$tdir/stderr.log"

  if MOCK_PROVIDER=github MOCK_SCENARIO=github_metadata_not_found PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_pr_context_github.sh" \
      --token token \
      --pr-api-url "https://api.github.com/repos/o/r/pulls/1" \
      --changes-file "$tdir/changes.diff" \
    >"$stderr_log" 2>&1; then
    return 1
  fi

  assert_contains "$stderr_log" "Error: Failed to fetch PR metadata. HTTP status: 404"
}

main() {
  run_test "github_success" run_github_success
  run_test "github_unavailable_fallback" run_github_unavailable_fallback
  run_test "github_truncation_warning" run_github_truncation_warning
  run_test "github_metadata_not_found" run_github_metadata_not_found
  print_summary
  [ "$fail_count" -eq 0 ]
}

main "$@"
