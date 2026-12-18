#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$PWD/.tools:$PATH" KUBECONFIG="$PWD/.state/kubeconfig"
version=$(awk '/^version:/ {print $2}' kbot/Chart.yaml)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
tag="v$version"
repo=vladtara/nProject
url="https://github.com/$repo/releases/download/$tag/kbot-$version.tgz"
case "$1" in
  publish)
    sha=$(git rev-parse HEAD)
    [[ $(gh api "repos/$repo/commits/main" --jq .sha) == "$sha" ]] || {
      echo "Publish only the current main commit." >&2
      exit 1
    }
    git diff --quiet HEAD -- . ../../kbot
    grep -Fq "$url" kbot/README.md
    cd .state/dist
    assets=("kbot-$version.tgz" "kbot-$version-amd64.tar.gz" "kbot-$version-arm64.tar.gz")
    sha256sum "${assets[@]}" > SHA256SUMS
    gh release create "$tag" -R "$repo" --target "$sha" --draft \
      --title "Kbot $version · First Helm release" --notes-file ../../kbot/README.md
    gh release upload "$tag" -R "$repo" "${assets[@]}" SHA256SUMS
    gh release edit "$tag" -R "$repo" --draft=false --latest
    gh release list -R "$repo" --limit 5
    gh release view "$tag" -R "$repo" --json assets --jq '.assets[].url' | grep -Fx "$url"
    ;;
  install)
    [[ $(kubectl config current-context) == kind-np-kbot-release ]]
    dest="$PWD/.state/published"
    mkdir -p "$dest"
    gh release download "$tag" -R "$repo" --dir "$dest" --clobber
    (cd "$dest" && sha256sum -c SHA256SUMS)
    curl -fsSL --retry 5 --retry-all-errors "$url" -o .state/public.tgz
    cmp .state/public.tgz "$dest/kbot-$version.tgz"
    bash scripts/load.sh "$dest"
    helm install kbot "$url" -n kbot-install --atomic --timeout 2m
    trap 'helm uninstall kbot -n kbot-install --wait --timeout 90s' EXIT
    bash scripts/test.sh kbot-install
    echo "$url"
    ;;
  *) exit 2 ;;
esac
