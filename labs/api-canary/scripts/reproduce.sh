#!/usr/bin/env bash
# Separate, short-lived Helm releases reproduce the ticket before the Flux rollout.
set -euo pipefail
cd "$(dirname "$0")/.."
export KUBECONFIG="$PWD/.state/kubeconfig" PATH="$PWD/.tools:$PATH"
[[ $(kubectl config current-context) == kind-np-api-canary ]]
export HELM_NAMESPACE=ticket
case "$1" in
  current)
    cd .state/go-demo-app
    helm install current-version ./helm --create-namespace
    ;;
  broken)
    cd .state/go-demo-app
    [[ ! -e ../broken/templates/cm.yaml ]] || rm ../broken/templates/cm.yaml
    mkdir -p ../broken/templates
    printf 'apiVersion: v2\nname: repro\nversion: 0.1.0\n' > ../broken/Chart.yaml
    helm template new-version ./helm -s templates/api-deploy.yaml --set image.tag=build-802e329 > ../broken/templates/api.yaml
    helm install new-version ../broken
    ;;
  partial)
    cd .state/go-demo-app
    helm template new-version ./helm -s templates/app-configmap.yaml > ../broken/templates/cm.yaml
    helm upgrade new-version ../broken
    ;;
  diagnose)
    kubectl -n ticket get pods,services
    kubectl -n ticket describe pods -l app=new-version-api | tail -25
    kubectl -n ticket get cm,secret -o name | grep -E '^(configmap|secret)/(current|new)-version'
    ;;
  clean)
    helm uninstall new-version --ignore-not-found
    helm uninstall current-version --ignore-not-found
    kubectl -n ticket delete pvc current-version-nats-js-pvc-current-version-nats-0 --ignore-not-found --timeout=90s
    ;;
esac
