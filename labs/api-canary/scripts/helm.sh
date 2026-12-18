#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .tools .state
if [[ ! -x .tools/helm ]]; then
  curl -fsSL --retry 3 https://get.helm.sh/helm-v3.19.4-linux-amd64.tar.gz -o .tools/helm.tar.gz
  echo '759c656fbd9c11e6a47784ecbeac6ad1eb16a9e76d202e51163ab78504848862  .tools/helm.tar.gz' | sha256sum -c -
  tar -xzf .tools/helm.tar.gz --strip-components=1 -C .tools linux-amd64/helm
fi
rev=41810beb32195656fe00a2fdf80e90be98361656
dir=.state/go-demo-app
if [[ ! -d $dir ]]; then
  git clone --depth=1 https://github.com/den-vasyliev/go-demo-app.git "$dir"
  if [[ $(git -C "$dir" rev-parse HEAD) != "$rev" ]]; then
    git -C "$dir" fetch --depth=1 origin "$rev"
    git -C "$dir" checkout --detach "$rev"
  fi
fi
[[ $(git -C "$dir" rev-parse HEAD) == "$rev" ]]
git -C "$dir" diff --quiet HEAD -- helm
