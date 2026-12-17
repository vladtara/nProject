#!/usr/bin/env bash
source scripts/context.sh
case "$1" in
  bootstrap)
    curl -fsSL --retry 3 https://github.com/controlplaneio-fluxcd/flux-operator/releases/download/v0.65.0/install.yaml -o .state/operator.yaml
    echo '91b4e9ea07ebc2f515938b85a9118db49ef955235d6ac08d89a51bd2067dd613  .state/operator.yaml' | sha256sum -c -
    kubectl apply --server-side -f .state/operator.yaml
    kubectl -n flux-system rollout status deployment/flux-operator --timeout=180s
    kubectl apply -f bootstrap/flux-instance.yaml
    kubectl -n flux-system wait fluxinstance/flux --for=condition=Ready --timeout=300s
    ;;
  status)
    kubectl get pods,svc -A
    kubectl get events -A --sort-by=.lastTimestamp | tail -15
    flux get all -A
    ;;
esac
