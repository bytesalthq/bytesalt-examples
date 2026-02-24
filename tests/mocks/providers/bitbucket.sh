#!/usr/bin/env bash
set -euo pipefail

status="500"
body='{"error":"unmatched request"}'

case "$scenario" in
  bitbucket_success_followed_redirect)
    if [ "$url" = "https://api.bitbucket.org/2.0/repositories/ws/repo/pullrequests/1" ]; then
      status="200"
      body='{"title":"BB PR","description":"BB Desc"}'
    elif [ "$url" = "https://api.bitbucket.org/2.0/repositories/ws/repo/pullrequests/1/diff" ]; then
      status="200"
      body=$'diff --git a/c.txt b/c.txt\n+bitbucket\n'
    fi
    ;;
  bitbucket_metadata_not_found)
    if [ "$url" = "https://api.bitbucket.org/2.0/repositories/ws/repo/pullrequests/1" ]; then
      status="404"
      body='{"type":"error","error":{"message":"Not Found"}}'
    fi
    ;;
  bitbucket_diff_unavailable)
    if [ "$url" = "https://api.bitbucket.org/2.0/repositories/ws/repo/pullrequests/1" ]; then
      status="200"
      body='{"title":"BB PR","description":"BB Desc"}'
    elif [ "$url" = "https://api.bitbucket.org/2.0/repositories/ws/repo/pullrequests/1/diff" ]; then
      status="502"
      body='{"message":"unavailable"}'
    fi
    ;;
esac
