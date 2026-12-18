#!/usr/bin/env bash
set -euo pipefail
name=$1 version=$2 sha=$3
dst=".state/image/plugins/$name.jpi"
check() { echo "$sha  $dst" | sha256sum --check --status; }
if [[ -s "$dst" ]] && check; then exit 0; fi
for site in https://updates.jenkins.io/download https://get.jenkins.io https://archives.jenkins.io; do
  if curl -fsSL --connect-timeout 10 --max-time 50 "$site/plugins/$name/$version/$name.hpi" -o "$dst" && check; then exit 0; fi
done
echo "Could not verify $name $version" >&2
exit 1
