#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
export GOOS=linux GOARCH=amd64
make test image
image=$(make -s image-ref)
docker run --rm --network none -e TELE_TOKEN=offline "$image" demo --once
if docker run --rm --network none "$image" start; then
  echo 'Bot unexpectedly accepted a missing token' >&2
  exit 1
fi
