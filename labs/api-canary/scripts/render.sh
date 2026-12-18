#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
export PATH="$PWD/.tools:$PATH" KUBECONFIG="$PWD/.state/kubeconfig"
root=$PWD
cd .state/go-demo-app
helm template current-version ./helm -n np-api-canary --skip-tests \
  --set api-gateway.service.type=ClusterIP,api-gateway.service.targetPort=8181 \
  --set nats.service.name=current-version-nats,nats.exporter.enabled=false,nats.natsbox.enabled=false,nats.reloader.enabled=false,nats.nats.jetstream.fileStorage.size=1Gi \
  > ../current.yaml
helm template new-version ./helm -n np-api-canary \
  -s templates/api-deploy.yaml \
  -s templates/api-svc.yaml \
  -s templates/app-configmap.yaml \
  -s templates/secret.yaml \
  --set image.tag=build-802e329 \
  --set api.header=qa \
  --set nats.service.name=current-version-nats > ../new.yaml
cd "$root"
python3 scripts/prepare.py
