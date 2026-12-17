# Source from a Rune task in Monitoring.
set -euo pipefail
umask 077
export KUBECONFIG="$PWD/.state/kubeconfig"
[[ -s $KUBECONFIG && $(kubectl config current-context) == kind-monitoring ]] || {
  echo "Expected local kind-monitoring context" >&2
  exit 1
}
kubectl get --raw=/readyz >/dev/null
