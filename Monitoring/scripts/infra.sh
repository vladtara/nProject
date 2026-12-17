#!/usr/bin/env bash
set -euo pipefail
umask 077
export PATH="$PWD/.tools:$PATH" KUBECONFIG="$PWD/.state/kubeconfig"
mkdir -p .state/registry-hosts/localhost:5000
cat >.state/registry-hosts/localhost:5000/hosts.toml <<'TOML'
[host."http://monitoring-control-plane:30500"]
  capabilities = ["pull", "resolve"]
TOML
stage=cluster
args=(-var=node_image=kindest/node:v1.37.0@sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5)
if [[ $1 == platform ]]; then
  [[ $(kubectl config current-context) == kind-monitoring ]]
  stage=platform
  pool=$(docker network inspect kind | python3 scripts/pool.py)
  args=(-var=enable_argocd=false "-var=load_balancer_range=$pool")
elif docker container inspect monitoring-control-plane >/dev/null 2>&1 && [[ ! -s infra/cluster/terraform.tfstate ]]; then
  echo 'Existing cluster without local state. Refusing to adopt.' >&2
  exit 1
fi
tf() { tofu -chdir="infra/$stage" "$@"; }
tf fmt -check
tf init -input=false -lockfile=readonly
tf validate
plan="$PWD/.state/$stage.tfplan"
tf plan -input=false -out="$plan" "${args[@]}"
if [[ $1 == plan ]]; then exit 0; fi
tf show -json "$plan" | jq -e 'all(.resource_changes[]?; .change.actions | index("delete") == null)' >/dev/null ||
  { echo "Deletion or replacement blocked" >&2; exit 1; }
tf apply -input=false "$plan"
