#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
export GOOS=linux GOARCH=amd64
out=labs/kbot-cicd/.state
mkdir -p "$out"
export DOCKER_CONFIG
DOCKER_CONFIG=$(mktemp -d)
trap 'rm -r -- "$DOCKER_CONFIG"' EXIT
printf '%s' "${GH_TOKEN:?}" | docker login ghcr.io -u "$GITHUB_ACTOR" --password-stdin
unset GH_TOKEN
image=$(make -s image-ref)
docker save "$image" | gzip -n > "$out/built.tar.gz"
id=$(bash labs/kbot-cicd/scripts/config-id.sh "$out/built.tar.gz")
make push
docker pull --platform linux/amd64 "$image"
docker save "$image" | gzip -n > "$out/pulled.tar.gz"
[[ $(bash labs/kbot-cicd/scripts/config-id.sh "$out/pulled.tar.gz") == "$id" ]]
printf 'image_id=%s\n' "$id" >> "$GITHUB_OUTPUT"
printf 'Published %s\n' "$image" >> "$GITHUB_STEP_SUMMARY"
