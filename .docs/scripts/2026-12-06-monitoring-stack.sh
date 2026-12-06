#!/usr/bin/env bash
set -euo pipefail
umask 077

repo=$(git rev-parse --show-toplevel)
project="$repo/Monitoring"
state="$project/.state"
export PATH="$project/.tools/bin:$PATH"
export TENV_ROOT="$project/.tools/tenv"
export TOFUENV_TOFU_VERSION
TOFUENV_TOFU_VERSION=$(cat "$project/.opentofu-version")
export KUBECONFIG="$state/kubeconfig"
export HELM_CACHE_HOME="$state/helm/cache"
export HELM_CONFIG_HOME="$state/helm/config"
export HELM_DATA_HOME="$state/helm/data"
export LC_ALL=C.UTF-8 LANG=C.UTF-8
mode=${1:-verify}
case "$mode" in up|verify|access|check) ;; *) echo 'Usage: monitoring-stack.sh [up|verify|access|check]' >&2; exit 2 ;; esac
test "${CODESPACES:-}" = true || { echo 'Run this script inside the monitoring Codespace.' >&2; exit 1; }
for tool in tofu helm kubectl docker python3 curl; do command -v "$tool" >/dev/null; done

assert_cluster() {
  test -s "$KUBECONFIG"
  test "$(kubectl config current-context)" = kind-monitoring
  kubectl get --raw=/readyz >/dev/null
}

apply_stage() {
  local stage=$1
  shift
  export TF_DATA_DIR="$state/tofu-$stage"
  tofu -chdir="$project/infra/$stage" init -input=false
  tofu -chdir="$project/infra/$stage" validate
  tofu -chdir="$project/infra/$stage" plan -input=false -out="$state/$stage.tfplan" "$@"
  tofu -chdir="$project/infra/$stage" show -json "$state/$stage.tfplan" > "$state/$stage-plan.json"
  python3 - "$state/$stage-plan.json" <<'PY'
import json, sys
plan = json.load(open(sys.argv[1]))
deletes = [r['address'] for r in plan.get('resource_changes', []) if 'delete' in r['change']['actions']]
if deletes:
    sys.exit('Refusing deletions or replacements without a separate review: ' + ', '.join(deletes))
PY
  tofu -chdir="$project/infra/$stage" apply -input=false "$state/$stage.tfplan"
}

forward() {
  local namespace=$1 service=$2 mapping=$3 health_path=$4
  local port=${mapping%%:*} pidfile="$state/forward-$service.pid"
  if [ -s "$pidfile" ] && kill -0 "$(cat "$pidfile")" 2>/dev/null; then
    python3 - "$(cat "$pidfile")" "$namespace" "$service" "$mapping" <<'PY'
import pathlib, sys
args = pathlib.Path('/proc', sys.argv[1], 'cmdline').read_bytes().decode().split('\0')
assert args[1:6] == ['-n', sys.argv[2], 'port-forward', 'service/' + sys.argv[3], sys.argv[4]], 'Port-forward PID belongs to another process'
PY
  else
    python3 - "$port" <<'PY'
import socket, sys
with socket.socket() as sock:
    sock.bind(('127.0.0.1', int(sys.argv[1])))
PY
    nohup kubectl -n "$namespace" port-forward "service/$service" "$mapping" --address 127.0.0.1 \
      > "$state/forward-$service.log" 2>&1 < /dev/null &
    printf '%s\n' "$!" > "$pidfile"
  fi
  for attempt in {1..60}; do
    if curl --fail --silent --max-time 2 "http://127.0.0.1:$port$health_path" >/dev/null; then return; fi
    sleep 2
  done
  cat "$state/forward-$service.log" >&2
  return 1
}

case "$mode" in
  check)
    assert_cluster
    tofu -chdir="$project" fmt -check -recursive infra
    for stage in cluster platform; do
      export TF_DATA_DIR="$state/tofu-$stage"
      tofu -chdir="$project/infra/$stage" validate
      args=()
      if [ "$stage" = platform ]; then args=(-var-file="$state/platform.auto.tfvars.json"); fi
      result=0
      tofu -chdir="$project/infra/$stage" plan -input=false -no-color -detailed-exitcode "${args[@]}" \
        > "$state/$stage-drift.log" 2>&1 || result=$?
      if [ "$result" -ne 0 ]; then
        printf '%s drift check exited %s. Review %s/%s-drift.log before applying changes.\n' "$stage" "$result" "$state" "$stage" >&2
        exit "$result"
      fi
      printf '%s: validation passed; plan reports no changes.\n' "$stage"
    done
    ;;
  up)
    docker info >/dev/null
    # Mount the parent directory: Docker's volume syntax treats ':' as a separator.
    mkdir -p "$state/registry-hosts/localhost:5000"
    if [ ! -f "$state/registry-hosts/localhost:5000/hosts.toml" ]; then
      cat > "$state/registry-hosts/localhost:5000/hosts.toml" <<'TOML'
[host."http://monitoring-control-plane:30500"]
  capabilities = ["pull", "resolve", "push"]
TOML
    fi
    if docker container inspect monitoring-control-plane >/dev/null 2>&1; then
      test -s "$project/infra/cluster/terraform.tfstate" || {
        echo 'A monitoring cluster exists without this lab state. Refusing to adopt it.' >&2
        exit 1
      }
      if [ "$(docker inspect --format '{{.State.Running}}' monitoring-control-plane)" != true ]; then
        docker start monitoring-control-plane >/dev/null
      fi
      api_ready=false
      for attempt in {1..90}; do
        if kubectl get --raw=/readyz --request-timeout=5s >/dev/null 2>&1; then
          api_ready=true
          break
        fi
        sleep 2
      done
      test "$api_ready" = true
    fi
    apply_stage cluster
    assert_cluster
    kubectl wait --for=condition=Ready nodes --all --timeout=300s
    docker network inspect kind > "$state/docker-network.json"
    python3 - "$state" <<'PY'
import ipaddress, json, pathlib, sys
state = pathlib.Path(sys.argv[1])
network = json.loads((state / 'docker-network.json').read_text())[0]
subnet = next(ipaddress.ip_network(c['Subnet']) for c in network['IPAM']['Config'] if ':' not in c['Subnet'])
occupied = {ipaddress.ip_interface(c['IPv4Address']).ip for c in network['Containers'].values() if c.get('IPv4Address')}
occupied.update(ipaddress.ip_address(c['Gateway']) for c in network['IPAM']['Config'] if c.get('Gateway') and ':' not in c['Gateway'])
path = state / 'platform.auto.tfvars.json'
if path.exists():
    span = json.loads(path.read_text())['load_balancer_range']
    first, last = map(ipaddress.ip_address, span.split('-'))
else:
    assert subnet.num_addresses >= 128, 'kind subnet is too small for this lab pool'
    first, last = subnet.broadcast_address - 32, subnet.broadcast_address - 17
assert first in subnet and last in subnet
assert subnet.network_address < first <= last < subnet.broadcast_address
assert not any(first <= address <= last for address in occupied), 'MetalLB pool overlaps a Docker container or gateway'
path.write_text(json.dumps({'load_balancer_range': f'{first}-{last}'}) + '\n')
print(f'MetalLB address range: {first}-{last}')
PY
    for chart in registry uptime-kuma; do
      helm lint "$project/charts/$chart"
      helm template "$chart" "$project/charts/$chart" > "$state/$chart-rendered.yaml"
    done
    range=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["load_balancer_range"])' "$state/platform.auto.tfvars.json")
    helm lint "$project/charts/addresses" --set "addresses[0]=$range"
    apply_stage platform -var-file="$state/platform.auto.tfvars.json"
    bash "$repo/.docs/scripts/2026-12-06-monitoring-stack.sh" verify
    ;;
  verify)
    assert_cluster
    kubectl get nodes -o wide
    helm list --all-namespaces
    kubectl -n registry rollout status deployment/registry --timeout=300s
    kubectl -n monitoring rollout status deployment/uptime-kuma --timeout=300s
    kubectl -n argocd rollout status deployment/argocd-server --timeout=300s
    kubectl -n argocd rollout status deployment/argocd-repo-server --timeout=300s
    kubectl -n argocd rollout status statefulset/argocd-application-controller --timeout=300s
    kubectl -n metallb-system rollout status deployment/metallb-controller --timeout=300s
    kubectl -n metallb-system rollout status daemonset/metallb-speaker --timeout=300s
    kubectl -n registry wait pvc/registry-data --for=jsonpath='{.status.phase}'=Bound --timeout=120s
    kubectl -n monitoring wait pvc/uptime-kuma-data --for=jsonpath='{.status.phase}'=Bound --timeout=120s
    kubectl -n metallb-system get ipaddresspool,l2advertisement
    curl --fail --silent --show-error --max-time 10 http://127.0.0.1:5000/v2/ >/dev/null
    bash "$repo/.docs/scripts/2026-12-06-monitoring-stack.sh" access
    printf 'Base stack checks passed. Application rollout and Keyword monitors are separate steps.\n'
    ;;
  access)
    assert_cluster
    forward argocd argocd-server 8080:80 /healthz
    forward monitoring uptime-kuma 3001:3001 /
    printf 'Argo CD: http://127.0.0.1:8080\nUptime Kuma: http://127.0.0.1:3001\n'
    ;;
esac
