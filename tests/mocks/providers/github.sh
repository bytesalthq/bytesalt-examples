#!/usr/bin/env bash
set -euo pipefail

status="500"
body='{"error":"unmatched request"}'

case "$scenario" in
  github_success)
    if [ "$url" = "https://api.github.com/repos/o/r/pulls/1" ] && [ "$accept_header" = "application/vnd.github+json" ]; then
      status="200"
      body='{"title":"GH PR","body":"GH Desc"}'
    elif [ "$url" = "https://api.github.com/repos/o/r/pulls/1" ] && [ "$accept_header" = "application/vnd.github.v3.diff" ]; then
      status="200"
      body=$'diff --git a/a.txt b/a.txt\n+hello\n'
    fi
    ;;
  github_metadata_not_found)
    if [ "$url" = "https://api.github.com/repos/o/r/pulls/1" ] && [ "$accept_header" = "application/vnd.github+json" ]; then
      status="404"
      body='{"message":"Not Found"}'
    fi
    ;;
  github_diff_unavailable)
    if [ "$url" = "https://api.github.com/repos/o/r/pulls/1" ] && [ "$accept_header" = "application/vnd.github+json" ]; then
      status="200"
      body='{"title":"GH PR","body":"GH Desc"}'
    elif [ "$url" = "https://api.github.com/repos/o/r/pulls/1" ] && [ "$accept_header" = "application/vnd.github.v3.diff" ]; then
      status="406"
      body='{"message":"diff too large"}'
    fi
    ;;
  github_large_diff)
    if [ "$url" = "https://api.github.com/repos/o/r/pulls/1" ] && [ "$accept_header" = "application/vnd.github+json" ]; then
      status="200"
      body='{"title":"GH PR","body":"GH Desc"}'
    elif [ "$url" = "https://api.github.com/repos/o/r/pulls/1" ] && [ "$accept_header" = "application/vnd.github.v3.diff" ]; then
      status="200"
      body='xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'
    fi
    ;;
esac
