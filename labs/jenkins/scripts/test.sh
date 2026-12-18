#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
export KUBECONFIG="$PWD/.state/kubeconfig"
[[ $(kubectl config current-context) == kind-np-jenkins ]]
k() { kubectl -n np-jenkins "$@"; }
k rollout status statefulset/jenkins --timeout=180s
tmp=$(mktemp -d .state/verify.XXXXXX)
k port-forward --address 127.0.0.1 svc/jenkins :8080 >"$tmp/forward" 2>&1 &
pid=$!
cleanup() {
  kill "$pid" 2>/dev/null || true
  unlink "$tmp/cookies" 2>/dev/null || true
  unlink "$tmp/forward"
  rmdir "$tmp"
}
trap cleanup EXIT
for i in {1..50}; do
  port=$(sed -n 's/^Forwarding from 127.0.0.1:\([0-9]*\) .*/\1/p' "$tmp/forward")
  [[ -n $port ]] && break
  sleep 0.2
done
[[ -n $port ]] || { cat "$tmp/forward"; exit 1; }
url=http://127.0.0.1:$port
password=$(k get secret jenkins -o jsonpath='{.data.jenkins-admin-password}' | base64 -d)
api() {
  curl -fsS --max-time 20 --config <(printf 'user = "admin:%s"\n' "$password") \
    -b "$tmp/cookies" -c "$tmp/cookies" "$@"
}
crumb=$(api "$url/crumbIssuer/api/json" | jq -er '.crumbRequestField + ":" + .crumb')
job="$url/job/kbot"
validate() {
  api -H "$crumb" -F "jenkinsfile=<$1" "$url/pipeline-model-converter/validate"
}
validate ../../pipeline/jenkins.groovy | grep -F 'Jenkinsfile successfully validated'
validate <(echo 'pipeline { agent any }') | grep -F 'Errors encountered' >/dev/null
echo 'Rejected invalid Jenkinsfile as expected.'

build() {
  local action=$1 binary=$2 headers queue number result info
  shift 2
  headers=$(api -H "$crumb" -D - -o /dev/null -d delay=0sec "$@" "$job/$action")
  queue=$(sed -nE 's@^[Ll]ocation: .*/queue/item/([0-9]+)/.*@\1@p' <<<"$headers")
  [[ -n $queue ]] || { echo "Missing Jenkins queue ID" >&2; exit 1; }
  for i in {1..90}; do
    number=$(api "$url/queue/item/$queue/api/json" | jq -r '.executable.number // empty')
    [[ -n $number ]] && break
    sleep 2
  done
  [[ -n $number ]] || { echo "Queue timeout" >&2; exit 1; }
  echo "Checking kbot #$number for $binary"
  for i in {1..300}; do
    info=$(api "$job/$number/api/json")
    result=$(jq -r '.result // empty' <<<"$info")
    [[ -n $result ]] && break
    sleep 3
  done
  if [[ $result != SUCCESS ]]; then
    api "$job/$number/consoleText" | tail -60
    exit 1
  fi
  jq -e --arg file "bin/$binary" 'any(.artifacts[]; .relativePath == $file)' <<<"$info" >/dev/null
  local sum actual
  sum=$(api "$job/$number/artifact/bin/$binary.sha256" | awk '{print $1}')
  actual=$(api "$job/$number/artifact/bin/$binary" | sha256sum | awk '{print $1}')
  [[ $sum == "$actual" ]]
  echo "SUCCESS $binary sha256=$sum"
}

# On first checkout Jenkins has not discovered the declarative parameters yet.
action=build
if api "$job/api/json" | jq -e 'any(.property[]; has("parameterDefinitions"))' >/dev/null; then
  action=buildWithParameters
fi
build "$action" kbot-linux-amd64
build buildWithParameters kbot-windows-arm64.exe -d OS=windows -d ARCH=arm64 -d SKIP_LINT=true

if [[ ${1:-} == matrix ]]; then
  for os in linux darwin windows; do
    for arch in amd64 arm64; do
      case "$os/$arch" in linux/amd64|windows/arm64) continue ;; esac
      file="kbot-$os-$arch"
      if [[ $os == windows ]]; then file+=.exe; fi
      build buildWithParameters "$file" -d "OS=$os" -d "ARCH=$arch" -d SKIP_TESTS=true
    done
  done
fi
