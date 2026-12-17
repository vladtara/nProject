#!/usr/bin/env bash
source scripts/context.sh
phase=$1
bash scripts/render.sh "$phase"
flux push artifact oci://127.0.0.1:5000/module5/releases:"$phase" \
  --path=".state/$phase" --source=https://github.com/vladtara/nProject/tree/main/Monitoring \
  --revision="$phase@sha256:$(tar -C ".state/$phase" -cf - . | sha256sum | cut -d' ' -f1)" \
  --insecure-registry --output json >.state/artifact.json
digest=$(jq -er '.digest' .state/artifact.json)
flux create source oci releases --url=oci://registry.registry.svc.cluster.local:5000/module5/releases \
  --digest="$digest" --insecure --export | kubectl apply -f -
flux reconcile source oci releases --timeout=2m
for stage in crds apps; do
  args=()
  if [[ $stage == apps ]]; then args+=(--depends-on=releases-crds); fi
  flux create kustomization "releases-$stage" --source=OCIRepository/releases --path="./$stage" \
    --wait --prune --timeout=3m "${args[@]}" --export | kubectl apply -f -
  flux reconcile kustomization "releases-$stage" --timeout=4m
done
kubectl -n rollout wait service/version --for=jsonpath='{.status.loadBalancer.ingress[0].ip}' --timeout=90s
ip=$(kubectl -n rollout get service/version -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
[[ ! -s .state/ip || $(<.state/ip) == "$ip" ]] || { echo "LoadBalancer IP changed" >&2; exit 1; }
echo "$ip" >.state/ip
echo "$phase" >.state/phase
echo "$phase http://$ip/ $digest"
