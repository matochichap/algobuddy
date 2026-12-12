#!/usr/bin/env bash
# Usage: changed-services.sh [<base sha>]
# Prints services=<JSON list> naming each service whose image must be rebuilt for HEAD: those whose
# files, or the shared package every image copies, changed since <base sha> (the last commit the
# publish workflow succeeded on). No base, or a base that isn't in this clone (e.g. force-pushed
# away), means every service is rebuilt.
set -euo pipefail

# Each Dockerfile builds from the repo root and copies only ./shared/ and its own ./<service>/.
SERVICES=(ui api-gateway user-service matching-service question-service collaboration-service)

base="${1:-}"
rebuild_all=false
if [[ -z "$base" ]] || ! git cat-file -e "${base}^{commit}" 2>/dev/null; then
  echo "No usable base commit (${base:-none}); building every service." >&2
  rebuild_all=true
fi

changed=()
for service in "${SERVICES[@]}"; do
  if [[ "$rebuild_all" == true ]] || ! git diff --quiet "$base" HEAD -- shared "$service"; then
    changed+=("$service")
  fi
done

if [[ "$rebuild_all" == false ]]; then
  if ((${#changed[@]})); then
    echo "Image files changed since ${base}:" >&2
    git diff --name-only "$base" HEAD -- shared "${SERVICES[@]}" >&2
  else
    echo "No image files changed since ${base}; skipping the build." >&2
  fi
fi

json="["
for i in "${!changed[@]}"; do
  ((i)) && json+=","
  json+="\"${changed[$i]}\""
done
json+="]"
echo "services=${json}"
