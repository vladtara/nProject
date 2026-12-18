#!/usr/bin/env bash
# Supply private values only to Flux post-build substitution.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
export KUBECONFIG="$PWD/.state/kubeconfig"
[[ $(kubectl config current-context) == kind-np-api-canary ]]
if [[ ! -s .state/qa.netrc ]]; then
  password=$(openssl rand -hex 24)
  printf 'machine 127.0.0.1 login qa password %s\n' "$password" > .state/qa.netrc
fi
if [[ ! -s .state/users || .state/qa.netrc -nt .state/users ]]; then
  hash=$(awk '{print $6}' .state/qa.netrc | openssl passwd -apr1 -stdin)
  printf 'qa:%s\n' "$hash" > .state/users
fi
# Use the demo license from the pinned local chart, without writing it to releases/.
license=$(awk '/^  license:/ {print $2}' .state/go-demo-app/helm/templates/secret.yaml)
[[ -n $license ]]
{
  printf 'demo_license=%s\n' "$license"
  printf 'qa_users=%s\n' "$(base64 -w0 .state/users)"
} | kubectl -n flux-system create secret generic api-inputs --from-env-file=/dev/stdin \
  --dry-run=client -o yaml | kubectl apply --server-side -f -
