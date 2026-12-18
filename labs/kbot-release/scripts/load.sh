#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export KUBECONFIG="$PWD/.state/kubeconfig"
[[ $(kubectl config current-context) == kind-np-kbot-release ]]
version=$(awk '/^version:/ {print $2}' kbot/Chart.yaml)
node=np-kbot-release-control-plane
[[ $(kubectl get nodes -o name) == node/$node ]]
gzip -dc "$1/kbot-$version-amd64.tar.gz" |
  docker exec -i "$node" ctr -n k8s.io images import --platform linux/amd64 -
