#!/usr/bin/env bash
set -euo pipefail

status="500"
body='{"error":"unmatched request"}'

case "$scenario" in
  azure_metadata)
    if [ "$url" = "https://dev.azure.com/org/proj/_apis/git/repositories/repo-id/pullRequests/1?api-version=7.1" ]; then
      status="200"
      body='{"title":"AZ PR","description":"AZ Desc"}'
    elif [ "$url" = "https://dev.azure.com/org/proj/_apis/git/repositories/repo-id/pullRequests/1/iterations?api-version=7.1" ]; then
      status="500"
      body='{"message":"unavailable"}'
    fi
    ;;
  azure_changes_success)
    if [ "$url" = "https://dev.azure.com/org/proj/_apis/git/repositories/repo-id/pullRequests/1?api-version=7.1" ]; then
      status="200"
      body='{"title":"AZ PR","description":"AZ Desc"}'
    elif [ "$url" = "https://dev.azure.com/org/proj/_apis/git/repositories/repo-id/pullRequests/1/iterations?api-version=7.1" ]; then
      status="200"
      body='{"value":[{"id":3}]}'
    elif [ "$url" = "https://dev.azure.com/org/proj/_apis/git/repositories/repo-id/pullRequests/1/iterations/3/changes?\$top=200&api-version=7.1" ]; then
      status="200"
      body='{"changeEntries":[{"changeType":"edit","item":{"path":"/src/app.js"}},{"changeType":"add","item":{"path":"/README.md"}}]}'
    fi
    ;;
  azure_metadata_not_found)
    if [ "$url" = "https://dev.azure.com/org/proj/_apis/git/repositories/repo-id/pullRequests/1?api-version=7.1" ]; then
      status="404"
      body='{"message":"TF401019: The Git repository with name or identifier repo-id does not exist."}'
    fi
    ;;
esac
