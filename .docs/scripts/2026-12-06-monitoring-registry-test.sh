#!/usr/bin/env bash
set -euo pipefail
umask 077

test "${CODESPACES:-}" = true
repo=$(git rev-parse --show-toplevel)
context="$repo/Monitoring/.state/registry-check"
image=localhost:5000/monitoring-bootstrap-check:v1
docker inspect monitoring-control-plane >/dev/null
curl --fail --silent --show-error --max-time 10 http://localhost:5000/v2/ >/dev/null
mkdir -p "$context"
printf 'Registry connectivity check\n' > "$context/check.txt"
printf 'FROM scratch\nCOPY check.txt /check.txt\n' > "$context/Dockerfile"
docker build --tag "$image" "$context"
docker push "$image"
docker exec monitoring-control-plane crictl pull "$image"
printf 'Registry test passed: host build and push, then pull through kind containerd.\n'
