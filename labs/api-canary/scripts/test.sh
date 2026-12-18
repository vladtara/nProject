#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export KUBECONFIG="$PWD/.state/kubeconfig"
[[ $(kubectl config current-context) == kind-np-api-canary ]]
lab() { kubectl --request-timeout=15s -n np-api-canary "$@"; }
for deployment in current-version-api new-version-api ambassador; do
  lab rollout status "deployment/$deployment" --timeout=90s
done
[[ $(lab get svc ambassador -o jsonpath='{.spec.type}') == ClusterIP ]]
[[ $(lab get svc new-version-api -o jsonpath='{.spec.type}') == ClusterIP ]]

tmp=$(mktemp -d)
kubectl -n np-api-canary port-forward --address 127.0.0.1 svc/ambassador :80 >"$tmp/forward" 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; rm -rf -- "$tmp"' EXIT
for i in {1..40}; do
  port=$(sed -n 's/^Forwarding from 127.0.0.1:\([0-9]*\) .*/\1/p' "$tmp/forward")
  [[ -n $port ]] && break
  sleep 0.25
done
[[ -n $port ]] || { cat "$tmp/forward" >&2; exit 1; }
url="http://127.0.0.1:$port/api/"
expect() {
  local code=$1 body=$2 actual
  shift 2
  actual=$(curl -q -sS --noproxy '*' --max-time 5 -o "$tmp/body" -w '%{http_code}' "$@" "$url")
  if [[ $actual != "$code" || ( -n $body && $(<"$tmp/body") != "$body" ) ]]; then
    echo "Expected $code $body, got HTTP $actual" >&2
    head -c 120 "$tmp/body" >&2
    exit 1
  fi
}

expect 401 '' -H 'X-Mode: qa'
expect 401 '' -H 'X-Mode: qa' -u qa:wrong
expect 200 k8sdiy-api:599e1af -H 'X-Mode: other'
echo 'Missing and invalid QA credentials rejected. Unknown mode returns stable.'
for i in {1..10}; do
  expect 200 k8sdiy-api:599e1af
  expect 200 k8sdiy-api:802e329 -H 'X-Mode: qa' --netrc-file .state/qa.netrc
done
echo '10 public requests → k8sdiy-api:599e1af, 10 authenticated QA requests → k8sdiy-api:802e329'

# Use the same Pod to distinguish an enforced policy from a broken network.
lab exec deploy/cache -- timeout 4 bash -c 'exec 3<>/dev/tcp/current-version-api/80'
result=0
lab exec deploy/cache -- timeout 3 bash -c 'exec 3<>/dev/tcp/new-version-api/80' 2>"$tmp/policy" || result=$?
if [[ $result != 124 ]]; then
  cat "$tmp/policy" >&2
  echo "Expected the direct connection from cache to canary to time out, got exit $result" >&2
  exit 1
fi
echo 'The cache Pod can reach stable directly. Its direct connection to canary timed out.'
