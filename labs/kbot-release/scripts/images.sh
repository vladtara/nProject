#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
lab=$PWD
version=$(awk '/^version:/ {print $2}' kbot/Chart.yaml)
mkdir -p .state/image .state/dist
cp /etc/ssl/certs/ca-certificates.crt .state/image/
for arch in amd64 arm64; do
  image="localhost:5000/vladtara/kbot:$version-$arch"
  (cd ../../kbot && CGO_ENABLED=0 GOOS=linux GOARCH="$arch" go build -trimpath -o "$lab/.state/image/kbot" .)
  docker buildx build --load --provenance=false --platform "linux/$arch" -t "$image" -f Dockerfile .state/image
  [[ $(docker inspect --format '{{.Architecture}}' "$image") == "$arch" ]]
  docker save "$image" | gzip -n > ".state/dist/kbot-$version-$arch.tar.gz"
done
