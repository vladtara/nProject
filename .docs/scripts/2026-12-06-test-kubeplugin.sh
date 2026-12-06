#!/usr/bin/env bash
set -euo pipefail
umask 077

repo=$(git rev-parse --show-toplevel)
cd "$repo"
script=.docs/scripts/2026-12-06-test-kubeplugin.sh

if [[ ${1:-} == inside ]]; then
  test "${CODESPACES:-}" = true
  export KUBECONFIG="$repo/AsciiArtify/.state/argocd/kubeconfig"
  tools_dir="$repo/AsciiArtify/.tools"
  export PATH="$tools_dir:$PATH"
  test -s "$KUBECONFIG"
  test "$(kubectl config current-context)" = k3d-asciiartify-argocd
  if [[ $(docker inspect --format '{{.State.Running}}' k3d-asciiartify-argocd-server-0) != true ]]; then
    k3d cluster start asciiartify-argocd --wait
  fi
  ready=false
  for attempt in {1..60}; do
    if kubectl get --raw=/readyz > /dev/null 2>&1; then ready=true; break; fi
    sleep 3
  done
  test "$ready" = true
  kubectl wait --for=condition=Ready nodes --all --timeout=180s
  kubectl -n kube-system rollout status deployment/metrics-server --timeout=180s
  kubectl wait apiservice/v1beta1.metrics.k8s.io --for=condition=Available --timeout=180s
  bin_dir=$(git rev-parse --git-path kubeplugin-test/bin)
  mkdir -p "$bin_dir"
  if [[ ! -x "$bin_dir/kubectl-kubeplugin" ]] || ! cmp -s scripts/kubeplugin "$bin_dir/kubectl-kubeplugin"; then
    install -m 755 scripts/kubeplugin "$bin_dir/kubectl-kubeplugin"
  fi
  export PATH="$repo/$bin_dir:$PATH"
  kubectl plugin list
  kubectl kubeplugin --help
  ready=false
  for attempt in {1..30}; do
    if kubectl top pods --namespace=kube-system --no-headers > /dev/null; then ready=true; break; fi
    sleep 5
  done
  test "$ready" = true
  kubectl kubeplugin kube-system > scripts/kube-system-stats.txt
  python3 - <<'PY'
from pathlib import Path
lines=Path('scripts/kube-system-stats.txt').read_text().splitlines()
assert lines[0] == 'Resource, Namespace, Name, CPU, Memory'
assert len(lines) > 1, 'Expected real pod metrics'
for line in lines[1:]:
    fields=line.split(', ')
    assert len(fields)==5 and fields[:2]==['pod','kube-system']
    assert all(fields)
print('PASS: kubectl discovered the plugin and returned real kube-system pod metrics')
PY
  cat scripts/kube-system-stats.txt
  date -u +%FT%TZ
  exit 0
fi

[[ $# -eq 0 ]] || { printf 'Usage: bash %s\n' "$script" >&2; exit 2; }
identity() {
  test "$(git config user.name)" = vladtara
  gh auth status >&2
  if [[ $(gh api user --jq .login) != vladtara ]]; then gh auth switch --user vladtara >&2; fi
  gh auth status >&2
  test "$(gh api user --jq .login)" = vladtara
}
gh_write() { identity; gh "$@"; }

codespace=$(cat AsciiArtify/.state/argocd/codespace-name)
[[ "$codespace" =~ ^[a-z0-9-]+$ ]]
test "$(gh api "/user/codespaces/$codespace" --jq .repository.full_name)" = vladtara/nProject
if [[ $(gh api "/user/codespaces/$codespace" --jq .state) == Shutdown ]]; then
  gh_write api --method POST "/user/codespaces/$codespace/start" >/dev/null
fi
ready=false
for attempt in {1..60}; do
  status=$(gh api "/user/codespaces/$codespace" --jq .state)
  case "$status" in
    Available) ready=true; break ;;
    Failed|Deleted) printf 'Codespace state: %s\n' "$status" >&2; exit 1 ;;
  esac
  sleep 5
done
test "$ready" = true

archive=$(git rev-parse --git-path kubeplugin-test.tar.gz)
tar -czf "$archive" scripts/kubeplugin "$script"
gh_write codespace cp -e -c "$codespace" "$archive" remote:/tmp/kubeplugin-test.tar.gz
gh_write codespace ssh -c "$codespace" -- \
  'cd /workspaces/nProject && tar -xzf /tmp/kubeplugin-test.tar.gz && bash .docs/scripts/2026-12-06-test-kubeplugin.sh inside'
gh_write codespace cp -e -c "$codespace" \
  remote:/workspaces/nProject/scripts/kube-system-stats.txt scripts/kube-system-stats.txt
