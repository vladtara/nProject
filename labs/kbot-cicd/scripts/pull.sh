#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export KUBECONFIG="$PWD/.state/kubeconfig"
[[ $(kubectl config current-context) == kind-np-kbot-cicd ]]
namespace=np-kbot-cicd
account='{"apiVersion":"v1","kind":"ServiceAccount","metadata":{"name":"kbot-pull"},"automountServiceAccountToken":false}'
if [[ -n ${GHCR_TOKEN:-} ]]; then
  jq -nc '{auths:{"ghcr.io":{auth:(("vladtara:"+env.GHCR_TOKEN)|@base64)}}}' |
    kubectl -n "$namespace" create secret generic ghcr-pull --type=kubernetes.io/dockerconfigjson \
      --from-file=.dockerconfigjson=/dev/stdin --dry-run=client -o yaml |
    kubectl apply --server-side -f -
  account=$(jq '.imagePullSecrets=[{"name":"ghcr-pull"}]' <<<"$account")
elif [[ ${GITHUB_ACTIONS:-} == true ]]; then
  echo 'Missing runner package credential' >&2
  exit 1
else
  tag=$(awk '/^  tag:/ {gsub(/"/,"",$2);print $2}' helm/values.yaml)
  id=$(awk '/^  id:/ {gsub(/"/,"",$2);print $2}' helm/values.yaml)
  [[ $id =~ ^sha256:[0-9a-f]{64}$ && $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+-[0-9a-f]{7}$ ]]
  image="ghcr.io/vladtara/kbot:$tag-linux-amd64"
  tmp=$(mktemp -d)
  trap 'rm -r -- "$tmp"' EXIT
  if docker pull "$image"; then
    docker save "$image" | gzip -n > "$tmp/image.tar.gz"
  else
    sha=$(git rev-parse --verify "${tag##*-}^{commit}")
    run=$(gh run list --branch develop --commit "$sha" --event push --json databaseId,workflowName \
      --jq 'map(select(.workflowName == "Kbot CI/CD"))[0].databaseId')
    [[ $run =~ ^[0-9]+$ ]]
    gh run download "$run" -n "kbot-$sha" -D "$tmp"
  fi
  [[ $(bash scripts/config-id.sh "$tmp/image.tar.gz") == "$id" ]]
  gzip -dc "$tmp/image.tar.gz" | docker exec -i np-kbot-cicd-control-plane ctr -n k8s.io images import --platform linux/amd64 -
fi
kubectl -n "$namespace" apply --server-side -f - <<<"$account"
