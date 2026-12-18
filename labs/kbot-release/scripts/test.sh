#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export KUBECONFIG="$PWD/.state/kubeconfig"
[[ $(kubectl config current-context) == kind-np-kbot-release ]]
ns=${1:-np-kbot-release}
if [[ $ns == np-kbot-release ]]; then
  kubectl -n "$ns" wait helmrelease/kbot --for=condition=Ready --timeout=120s
fi
kubectl -n "$ns" rollout status deployment/kbot --timeout=90s
version=$(awk '/^version:/ {print $2}' kbot/Chart.yaml)
kubectl -n "$ns" get deployment kbot -o json | jq -e --arg v "$version" '
  .status.readyReplicas == 1 and
  (.spec.template.spec.containers[0] |
    .image == ("localhost:5000/vladtara/kbot:" + $v + "-amd64") and
    .env[0].valueFrom.secretKeyRef == {name:"kbot-demo",key:"TELE_TOKEN"})'
kubectl -n "$ns" logs deployment/kbot --tail=10 | grep -Fx "Demo reply verified: kbot $version" | tail -1
