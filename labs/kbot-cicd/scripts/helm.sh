#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .tools .state/dist
if [[ ! -x .tools/helm ]]; then
  curl -fsSL --retry 5 --retry-all-errors --connect-timeout 15 https://get.helm.sh/helm-v3.19.4-linux-amd64.tar.gz -o .tools/helm.tar.gz
  echo '759c656fbd9c11e6a47784ecbeac6ad1eb16a9e76d202e51163ab78504848862  .tools/helm.tar.gz' | sha256sum -c -
  tar -xzf .tools/helm.tar.gz --strip-components=1 -C .tools linux-amd64/helm
fi
