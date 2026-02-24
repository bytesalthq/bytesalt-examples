#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TEST_DIR="$ROOT_DIR/tests"
TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

if ! command -v jq >/dev/null 2>&1; then
  echo "Error: jq is required to run script tests." >&2
  exit 1
fi

chmod +x "$TEST_DIR/mocks/curl"

tests=(
  "$TEST_DIR/fetch_pr_context_github_test.sh"
  "$TEST_DIR/fetch_mr_context_gitlab_test.sh"
  "$TEST_DIR/fetch_pr_context_bitbucket_test.sh"
  "$TEST_DIR/fetch_pr_context_azure_test.sh"
)

pass_count=0
fail_count=0

for test_file in "${tests[@]}"; do
  echo
  echo "Running $(basename "$test_file")"
  if TMP_ROOT="$TMP_ROOT" bash "$test_file"; then
    pass_count=$((pass_count + 1))
  else
    fail_count=$((fail_count + 1))
  fi
done

echo
echo "Test files passed: $pass_count"
echo "Test files failed: $fail_count"

[ "$fail_count" -eq 0 ]
