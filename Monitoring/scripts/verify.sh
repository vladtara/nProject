#!/usr/bin/env bash
source scripts/context.sh
phase=$(<.state/phase)
digest=$(jq -er .digest .state/artifact.json)
kubectl wait --for=condition=Ready nodes --all --timeout=90s
kubectl -n flux-system wait fluxinstance/flux ocirepository/releases --for=condition=Ready --timeout=90s
[[ $(kubectl -n flux-system get ocirepository/releases -o jsonpath='{.status.artifact.revision}') == "$digest" ]]
for stage in crds apps; do
  res="kustomization.kustomize.toolkit.fluxcd.io/releases-$stage"
  kubectl -n flux-system wait "$res" --for=condition=Ready --timeout=120s
  [[ $(kubectl -n flux-system get "$res" -o jsonpath='{.status.lastAppliedRevision}') == "$digest" ]]
done
case "$phase" in blue|prepare) target=v1 ;; canary) target=canary ;; green) target=v2 ;; *) exit 1 ;; esac
[[ $(kubectl -n rollout get service/version -o jsonpath='{.spec.selector.backend}') == "$target" ]]
[[ $(kubectl -n rollout get service/version -o jsonpath='{.status.loadBalancer.ingress[0].ip}') == "$(<.state/ip)" ]]
python3 scripts/sample.py "$phase" "$(<.state/ip)" "$digest"
