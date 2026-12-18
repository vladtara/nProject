#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$PWD/.tools:$PATH" KUBECONFIG="$PWD/.state/kubeconfig"
version=$(awk '/^version:/ {print $2}' kbot/Chart.yaml)
helm lint --strict kbot
helm template kbot kbot > .state/demo.yaml
helm template kbot kbot --set image.arch=arm64,TELE_TOKEN.existingSecret=telegram > .state/live.yaml
grep -Fq "kbot:$version-amd64" .state/demo.yaml
grep -Fq 'args: ["demo"]' .state/demo.yaml
grep -Fq "kbot:$version-arm64" .state/live.yaml
grep -Fq 'args: ["start"]' .state/live.yaml
grep -Fq 'name: "telegram"' .state/live.yaml
if grep -q '^kind: Secret' .state/live.yaml; then exit 1; fi
if helm template kbot kbot --set image.arch=invalid >/dev/null 2>&1; then exit 1; fi
grep -Fq "tag: \"$version\"" releases/apps/kbot.yaml
helm package kbot -d .state/dist
