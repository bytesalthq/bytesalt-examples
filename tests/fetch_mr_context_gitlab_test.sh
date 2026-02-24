#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

run_gitlab_success() {
  local tdir="$TMP_ROOT/gitlab_success"
  mkdir -p "$tdir"
  local details="$tdir/details.txt"
  local changes="$tdir/changes.diff"
  local stderr_log="$tdir/stderr.log"

  MOCK_PROVIDER=gitlab MOCK_SCENARIO=gitlab_success PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_mr_context_gitlab.sh" \
      --token token \
      --auth-mode job-token \
      --api-v4-url "https://gitlab.example/api/v4" \
      --project-id 99 \
      --mr-iid 1 \
      --details-file "$details" \
      --changes-file "$changes" \
    2>"$stderr_log"

  assert_contains "$details" "Title: GL MR" &&
    assert_contains "$details" "Description: GL Desc" &&
    assert_contains "$changes" "diff --git" &&
    ! grep -Fq "WARNING:" "$stderr_log"
}

run_gitlab_placeholder_fallback() {
  local tdir="$TMP_ROOT/gitlab_fallback"
  mkdir -p "$tdir"
  local details="$tdir/details.txt"
  local changes="$tdir/changes.diff"
  local stderr_log="$tdir/stderr.log"

  MOCK_PROVIDER=gitlab MOCK_SCENARIO=gitlab_diff_unavailable PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_mr_context_gitlab.sh" \
      --token token \
      --auth-mode job-token \
      --api-v4-url "https://gitlab.example/api/v4" \
      --project-id 99 \
      --mr-iid 1 \
      --details-file "$details" \
      --changes-file "$changes" \
    2>"$stderr_log"

  assert_contains "$details" "Title: GL MR" &&
    assert_contains "$details" "Description: GL Desc" &&
    assert_contains "$changes" "Diff unavailable: too large or not provided by API." &&
    assert_contains "$stderr_log" "WARNING: Diff API unavailable (http_status=413)."
}

run_gitlab_raw_diffs_limited_200() {
  local tdir="$TMP_ROOT/gitlab_limited_200"
  mkdir -p "$tdir"
  local details="$tdir/details.txt"
  local changes="$tdir/changes.diff"
  local stderr_log="$tdir/stderr.log"

  MOCK_PROVIDER=gitlab MOCK_SCENARIO=gitlab_raw_diffs_limited_200 PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_mr_context_gitlab.sh" \
      --token token \
      --auth-mode job-token \
      --api-v4-url "https://gitlab.example/api/v4" \
      --project-id 99 \
      --mr-iid 1 \
      --details-file "$details" \
      --changes-file "$changes" \
    2>"$stderr_log"

  assert_contains "$details" "Title: GL MR" &&
    assert_contains "$details" "Description: GL Desc" &&
    assert_contains "$changes" "diff --git" &&
    ! grep -Fq "WARNING: Diff API unavailable" "$stderr_log"
}

run_gitlab_metadata_not_found() {
  local tdir="$TMP_ROOT/gitlab_metadata_not_found"
  mkdir -p "$tdir"
  local stderr_log="$tdir/stderr.log"

  if MOCK_PROVIDER=gitlab MOCK_SCENARIO=gitlab_metadata_not_found PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_mr_context_gitlab.sh" \
      --token token \
      --auth-mode job-token \
      --api-v4-url "https://gitlab.example/api/v4" \
      --project-id 99 \
      --mr-iid 1 \
      --changes-file "$tdir/changes.diff" \
    >"$stderr_log" 2>&1; then
    return 1
  fi

  assert_contains "$stderr_log" "Error: Failed to fetch merge request metadata. HTTP status: 404"
}

run_gitlab_private_token_mode() {
  local tdir="$TMP_ROOT/gitlab_private_mode"
  mkdir -p "$tdir"
  local changes="$tdir/changes.diff"
  local stderr_log="$tdir/stderr.log"

  MOCK_PROVIDER=gitlab MOCK_SCENARIO=gitlab_private_token_mode PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_mr_context_gitlab.sh" \
      --token token \
      --auth-mode private-token \
      --api-v4-url "https://gitlab.example/api/v4" \
      --project-id 99 \
      --mr-iid 1 \
      --changes-file "$changes" \
    2>"$stderr_log"

  assert_contains "$changes" "diff --git" &&
    ! grep -Fq "WARNING:" "$stderr_log"
}

run_gitlab_bearer_mode() {
  local tdir="$TMP_ROOT/gitlab_bearer_mode"
  mkdir -p "$tdir"
  local changes="$tdir/changes.diff"
  local stderr_log="$tdir/stderr.log"

  MOCK_PROVIDER=gitlab MOCK_SCENARIO=gitlab_bearer_mode PATH="$MOCK_DIR:$PATH" \
    bash "$ROOT_DIR/scripts/fetch_mr_context_gitlab.sh" \
      --token token \
      --auth-mode bearer \
      --api-v4-url "https://gitlab.example/api/v4" \
      --project-id 99 \
      --mr-iid 1 \
      --changes-file "$changes" \
    2>"$stderr_log"

  assert_contains "$changes" "diff --git" &&
    ! grep -Fq "WARNING:" "$stderr_log"
}

main() {
  run_test "gitlab_success" run_gitlab_success
  run_test "gitlab_placeholder_fallback" run_gitlab_placeholder_fallback
  run_test "gitlab_raw_diffs_limited_200" run_gitlab_raw_diffs_limited_200
  run_test "gitlab_metadata_not_found" run_gitlab_metadata_not_found
  run_test "gitlab_private_token_mode" run_gitlab_private_token_mode
  run_test "gitlab_bearer_mode" run_gitlab_bearer_mode
  print_summary
  [ "$fail_count" -eq 0 ]
}

main "$@"
