#!/usr/bin/env bash
# Usage: check-image-private.sh <owner>/<name>
# Exits 0 only if an anonymous pull of ghcr.io/<owner>/<name> is refused (private or not yet
# created). Exits 1 if the image is public or its visibility can't be determined (docs/operations.md).
set -uo pipefail

image="${1:?usage: check-image-private.sh <owner>/<name>}"

token_response="$(curl -sS -w '\n%{http_code}' "https://ghcr.io/token?scope=repository:${image}:pull")" || {
  echo "Could not reach ghcr.io; refusing to publish." >&2
  exit 1
}
token_status="$(tail -n1 <<<"$token_response")"
case "$token_status" in
  401 | 403)
    echo "ghcr.io/${image}: anonymous pull refused (HTTP ${token_status}): private or not yet created."
    exit 0
    ;;
  200) ;;
  *)
    echo "ghcr.io/${image}: unexpected HTTP ${token_status} for an anonymous token; refusing to publish." >&2
    exit 1
    ;;
esac

token="$(head -n -1 <<<"$token_response" | sed -n 's/.*"token":"\([^"]*\)".*/\1/p')"
tags_status="$(curl -sS -o /dev/null -w '%{http_code}' -H "Authorization: Bearer ${token}" \
  "https://ghcr.io/v2/${image}/tags/list")" || tags_status="error"
case "$tags_status" in
  200)
    echo "ghcr.io/${image} is PUBLIC (anonymous pull allowed); refusing to publish." >&2
    exit 1
    ;;
  401 | 403 | 404)
    echo "ghcr.io/${image}: anonymous pull refused (HTTP ${tags_status}): private or not yet created."
    exit 0
    ;;
  *)
    echo "ghcr.io/${image}: unexpected HTTP ${tags_status} listing tags; refusing to publish." >&2
    exit 1
    ;;
esac
