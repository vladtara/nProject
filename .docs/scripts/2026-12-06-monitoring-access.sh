#!/usr/bin/env bash
set -euo pipefail
umask 077

repo=$(git rev-parse --show-toplevel)
cd "$repo"
state="$repo/Monitoring/.state"
codespace=$(cat "$state/codespace-name")
[[ "$codespace" =~ ^[a-z0-9-]+$ ]]
test "$(gh api "/user/codespaces/$codespace" --jq .display_name)" = monitoring-kind-lab
test "$(gh api "/user/codespaces/$codespace" --jq .repository.full_name)" = vladtara/nProject

identity() {
  test "$(git config user.name)" = vladtara
  gh auth status >&2
  if [ "$(gh api user --jq .login)" != vladtara ]; then gh auth switch --user vladtara >&2; fi
  gh auth status >&2
  test "$(gh api user --jq .login)" = vladtara
}

mkdir -p "$repo/Monitoring/evidence"
identity
gh codespace ssh -c "$codespace" -- \
  'cd /workspaces/nProject/Monitoring && date -u +%FT%TZ && .tools/bin/rune verify' \
  | tee "$repo/Monitoring/evidence/base-stack.txt"
identity
gh codespace ssh -c "$codespace" -- \
  'cd /workspaces/nProject/Monitoring && .tools/bin/rune registry-test validate' \
  2>&1 | tee "$repo/Monitoring/evidence/registry-and-validation.txt"

for port in 3001 8080; do
  local_port=$((port + 20000))
  python3 - "$local_port" <<'PY'
import socket, sys
with socket.socket() as sock:
    sock.bind(('127.0.0.1', int(sys.argv[1])))
PY
  identity
  gh codespace ports forward "$port:$local_port" -c "$codespace" > "$state/tunnel-$port.log" 2>&1 &
  tunnel_pid=$!
  trap 'kill "$tunnel_pid" 2>/dev/null || true' EXIT
  ready=false
  for attempt in {1..30}; do
    kill -0 "$tunnel_pid"
    if curl --fail --location --silent --max-time 5 "http://127.0.0.1:$local_port/" > "$state/ui-$port.html"; then
      ready=true
      break
    fi
    sleep 2
  done
  test "$ready" = true
  python3 - "$port" "$state/ui-$port.html" <<'PY'
import pathlib, sys
title = 'Uptime Kuma' if sys.argv[1] == '3001' else 'Argo CD'
assert title in pathlib.Path(sys.argv[2]).read_text(), 'Unexpected UI response'
print(title + ' HTML response verified')
PY
  kill "$tunnel_pid"
  wait "$tunnel_pid" 2>/dev/null || true
  trap - EXIT
  identity
  gh codespace ports visibility "$port:private" -c "$codespace"
done

for stage in cluster platform; do
  gh codespace cp -e -c "$codespace" \
    "remote:/workspaces/nProject/Monitoring/infra/$stage/.terraform.lock.hcl" \
    "$repo/Monitoring/infra/$stage/.terraform.lock.hcl"
done
gh codespace ports -c "$codespace" --json sourcePort,visibility,browseUrl \
  > "$repo/Monitoring/evidence/access.json"
printf 'Kuma: https://%s-3001.app.github.dev\nArgo CD: https://%s-8080.app.github.dev\n' "$codespace" "$codespace"
