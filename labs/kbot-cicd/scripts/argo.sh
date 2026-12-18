#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=10.20.12
if [[ ! -s .state/argo.tgz ]]; then
  curl -fsSL --retry 5 --retry-all-errors --connect-timeout 15 "https://github.com/argoproj/argo-helm/releases/download/argo-cd-$version/argo-cd-$version.tgz" -o .state/argo.tgz
fi
echo 'f97db3ace770f5e137a21fe0faaa4b5b849276991c4062c1e88ace8b6c147d22  .state/argo.tgz' | sha256sum -c -
.tools/helm push .state/argo.tgz "oci://127.0.0.1:$1/charts" --plain-http
