#!/usr/bin/env bash
set -euo pipefail

status="500"
body='{"error":"unmatched request"}'

case "$scenario" in
  gitlab_success)
    if [ "$url" = "https://gitlab.example/api/v4/projects/99/merge_requests/1" ] && [ "$auth_header" = "JOB-TOKEN: token" ]; then
      status="200"
      body='{"title":"GL MR","description":"GL Desc"}'
    elif [ "$url" = "https://gitlab.example/api/v4/projects/99/merge_requests/1/raw_diffs" ] && [ "$auth_header" = "JOB-TOKEN: token" ]; then
      status="200"
      body=$'diff --git a/b.txt b/b.txt\n+gitlab\n'
    fi
    ;;
  gitlab_diff_unavailable)
    if [ "$url" = "https://gitlab.example/api/v4/projects/99/merge_requests/1" ] && [ "$auth_header" = "JOB-TOKEN: token" ]; then
      status="200"
      body='{"title":"GL MR","description":"GL Desc"}'
    elif [ "$url" = "https://gitlab.example/api/v4/projects/99/merge_requests/1/raw_diffs" ] && [ "$auth_header" = "JOB-TOKEN: token" ]; then
      status="413"
      body='{"message":"too large"}'
    fi
    ;;
  gitlab_raw_diffs_limited_200)
    if [ "$url" = "https://gitlab.example/api/v4/projects/99/merge_requests/1" ] && [ "$auth_header" = "JOB-TOKEN: token" ]; then
      status="200"
      body='{"title":"GL MR","description":"GL Desc"}'
    elif [ "$url" = "https://gitlab.example/api/v4/projects/99/merge_requests/1/raw_diffs" ] && [ "$auth_header" = "JOB-TOKEN: token" ]; then
      status="200"
      body=$'diff --git a/limited.txt b/limited.txt\n+partial\n'
    fi
    ;;
  gitlab_metadata_not_found)
    if [ "$url" = "https://gitlab.example/api/v4/projects/99/merge_requests/1" ] && [ "$auth_header" = "JOB-TOKEN: token" ]; then
      status="404"
      body='{"message":"404 Merge Request Not Found"}'
    fi
    ;;
  gitlab_private_token_mode)
    if [ "$url" = "https://gitlab.example/api/v4/projects/99/merge_requests/1" ] && [ "$auth_header" = "PRIVATE-TOKEN: token" ]; then
      status="200"
      body='{"title":"GL MR","description":"GL Desc"}'
    elif [ "$url" = "https://gitlab.example/api/v4/projects/99/merge_requests/1/raw_diffs" ] && [ "$auth_header" = "PRIVATE-TOKEN: token" ]; then
      status="200"
      body=$'diff --git a/private.txt b/private.txt\n+private\n'
    fi
    ;;
  gitlab_bearer_mode)
    if [ "$url" = "https://gitlab.example/api/v4/projects/99/merge_requests/1" ] && [ "$auth_header" = "Authorization: Bearer token" ]; then
      status="200"
      body='{"title":"GL MR","description":"GL Desc"}'
    elif [ "$url" = "https://gitlab.example/api/v4/projects/99/merge_requests/1/raw_diffs" ] && [ "$auth_header" = "Authorization: Bearer token" ]; then
      status="200"
      body=$'diff --git a/bearer.txt b/bearer.txt\n+bearer\n'
    fi
    ;;
esac
