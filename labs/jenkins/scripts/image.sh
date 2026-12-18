#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .state/image/plugins
xargs -P 6 -n 3 bash scripts/plugin.sh <bootstrap/plugins.lock
image=docker.io/nproject/jenkins:2.580.3-go1.26.8
docker build --provenance=false -f bootstrap/Dockerfile -t "$image" .state/image
docker save "$image" | docker exec -i np-jenkins-control-plane ctr -n k8s.io images import -
