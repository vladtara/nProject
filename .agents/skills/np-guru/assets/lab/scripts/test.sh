#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export KUBECONFIG="$PWD/.state/kubeconfig"
[[ $(kubectl config current-context) == kind-np-__LAB__ ]]
kubectl -n np-__LAB__ rollout status deployment/web --timeout=90s
kubectl get --raw /api/v1/namespaces/np-__LAB__/services/web:80/proxy/ | grep -F 'Welcome to nginx!'
