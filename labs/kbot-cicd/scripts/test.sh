#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export KUBECONFIG="$PWD/.state/kubeconfig"
[[ $(kubectl config current-context) == kind-np-kbot-cicd ]]
expected=$(git rev-parse HEAD)
image=$(.tools/helm template kbot helm | awk '/^          image:/ {gsub(/"/,"",$2); print $2}')
id=$(awk '/^  id:/ {gsub(/"/,"",$2);print $2}' helm/values.yaml)
[[ $image =~ ^ghcr.io/vladtara/kbot:v[0-9]+\.[0-9]+\.[0-9]+-[a-f0-9]{7}-linux-amd64$ ]]
for i in {1..80}; do
  app=$(kubectl --request-timeout=10s -n argocd get application kbot -o json)
  if jq -e --arg rev "$expected" '.status.sync.revision == $rev and
    .status.sync.status == "Synced" and .status.health.status == "Healthy"' <<<"$app" >/dev/null; then
    break
  fi
  if (( i == 80 )); then
    jq '.status | {sync, health, conditions}' <<<"$app"
    exit 1
  fi
  sleep 3
done
echo "Argo CD Synced and Healthy at $expected"
bot() { kubectl -n np-kbot-cicd "$@"; }
bot rollout status deployment/kbot --timeout=90s
[[ $(bot get deploy kbot -o jsonpath='{.spec.template.spec.containers[0].image}') == "$image" ]]
actual=$(docker exec np-kbot-cicd-control-plane crictl inspecti "$image" | jq -er .status.id)
[[ "$actual" == "$id" ]] || { echo "Expected $id but node has $actual" >&2; exit 1; }
echo "Verified $image ($id)"
version=$(awk '/^appVersion:/ {gsub(/"/,"",$2);print $2}' helm/Chart.yaml)
bot logs deploy/kbot --tail=10 | grep -Fx "Demo reply verified: kbot $version" | tail -1
bot exec deployment/kbot -- /kbot demo --once | grep -Fx "Demo reply verified: kbot $version"
if bot exec deployment/kbot -- /kbot demo --once unexpected >.state/negative.log 2>&1; then exit 1; fi
grep -Ei 'unknown command|accepts 0 arg' .state/negative.log
