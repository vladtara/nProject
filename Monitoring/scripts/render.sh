#!/usr/bin/env bash
set -euo pipefail
case "$1" in
  blue|prepare) backend=v1 ;;
  canary) backend=canary ;;
  green) backend=v2 ;;
  *) exit 2 ;;
esac
bundle=".state/$1"
mkdir -p "$bundle/apps"
cp -r releases/crds "$bundle/"
sed 's/@V@/1/g' releases/apps/version.yaml.in >"$bundle/apps/v1.yaml"
sed "s/@BACKEND@/$backend/g" releases/apps/stable.yaml.in >"$bundle/apps/stable.yaml"
cat >"$bundle/apps/kustomization.yaml" <<'YAML'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
namespace: rollout
resources:
  - v1.yaml
  - stable.yaml
YAML
if [[ $1 != blue ]]; then
  sed 's/@V@/2/g' releases/apps/version.yaml.in >"$bundle/apps/v2.yaml"
  echo '  - v2.yaml' >>"$bundle/apps/kustomization.yaml"
fi
if [[ $1 == prepare || $1 == canary ]]; then
  cp releases/apps/canary.yaml "$bundle/apps/"
  echo '  - canary.yaml' >>"$bundle/apps/kustomization.yaml"
fi
kubectl kustomize "$bundle/crds" >/dev/null
kubectl kustomize "$bundle/apps" >/dev/null
