#!/usr/bin/env bash
source scripts/context.sh
kubectl -n monitoring port-forward --address=127.0.0.1 svc/uptime-kuma :3001 >.state/kuma-forward.log 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
for i in {1..60}; do
  port=$(sed -n 's/^Forwarding from 127.0.0.1:\([0-9]*\) .*/\1/p' .state/kuma-forward.log)
  [[ -n $port ]] && break
  sleep 0.5
done
[[ -n $port ]]
export KUMA_URL="http://127.0.0.1:$port"
node scripts/kuma.mjs "$@"
