#!/usr/bin/env bash
set -euo pipefail
umask 077

repo=$(git rev-parse --show-toplevel)
cd "$repo"
project="$repo/AsciiArtify"
state="$project/.state/mvp"
export PATH="$project/.tools:$PATH"
export KUBECONFIG="$project/.state/argocd/kubeconfig"
export LC_ALL=C.UTF-8 LANG=C.UTF-8
mode=${1:-help}
case "$mode" in deploy|product|wait-sync) ;; *) exit 2 ;; esac
test "${CODESPACES:-}" = true
test -s "$KUBECONFIG"
test "$(kubectl config current-context)" = k3d-asciiartify-argocd
test "$(kubectl get namespace kube-system -o jsonpath='{.metadata.uid}')" = "$(cat "$project/.state/argocd/argocd-installed")"

case "$mode" in
  deploy)
    mkdir -p "$state"
    kubectl -n argocd rollout status deployment/argocd-server --timeout=120s
    kubectl apply -f "$project/mvp/application.yaml"
    kubectl -n argocd get cm argocd-rbac-cm -o json | python3 -c '
import json, sys
policy = json.load(sys.stdin).get("data", {}).get("policy.csv", "")
line = "p, role:qa, applications, get, default/asciiartify-mvp, allow"
if line not in policy.splitlines():
    policy = policy.rstrip() + "\n" + line + "\n"
print(json.dumps({"data": {"policy.csv": policy}}))
' > "$state/rbac-patch.json"
    kubectl -n argocd patch cm argocd-rbac-cm --type merge --patch-file "$state/rbac-patch.json"
    ;;
  wait-sync)
    revision=${2:?Expected Git revision required}
    replicas=${3:?Expected replica count required}
    [[ "$revision" =~ ^[a-f0-9]{40}$ ]]
    [[ "$replicas" =~ ^[12]$ ]]
    matched=false
    for attempt in {1..90}; do
      kubectl -n argocd get application asciiartify-mvp -o json > "$state/application.json"
      if python3 - "$state/application.json" "$revision" <<'PY'
import json, sys
app = json.load(open(sys.argv[1]))
status = app.get('status', {})
sync = status.get('sync', {})
health = status.get('health', {}).get('status')
operation = status.get('operationState', {})
print('Revision:', sync.get('revision'), '| Sync:', sync.get('status'), '| Health:', health)
ok = (sync.get('revision') == sys.argv[2] and sync.get('status') == 'Synced'
      and health == 'Healthy' and operation.get('phase') == 'Succeeded'
      and operation.get('syncResult', {}).get('revision') == sys.argv[2])
sys.exit(0 if ok else 1)
PY
      then matched=true; break; fi
      sleep 10
    done
    test "$matched" = true
    kubectl -n asciiartify-mvp rollout status deployment/go-demo-app --timeout=180s
    kubectl -n asciiartify-mvp get deployment go-demo-app -o json | python3 -c '
import json, sys
d=json.load(sys.stdin); desired=int(sys.argv[1]); status=d["status"]
assert d["spec"]["replicas"] == desired
assert status.get("observedGeneration", 0) >= d["metadata"]["generation"]
assert status.get("updatedReplicas") == status.get("readyReplicas") == status.get("availableReplicas") == desired
print("PASS: ready replicas =", desired)
' "$replicas"
    kubectl -n asciiartify-mvp get pods -l app=go-demo-app
    ;;
  product)
    mkdir -p "$state"
    kubectl -n argocd wait application/asciiartify-mvp --for=jsonpath='{.status.sync.status}'=Synced --timeout=300s
    kubectl -n argocd wait application/asciiartify-mvp --for=jsonpath='{.status.health.status}'=Healthy --timeout=300s
    kubectl -n asciiartify-mvp rollout status deployment/go-demo-app --timeout=180s
    kubectl -n asciiartify-mvp port-forward service/go-demo-app 18081:80 --address 127.0.0.1 > "$state/forward.log" 2>&1 &
    forward_pid=$!
    trap 'kill "$forward_pid" 2>/dev/null || true' EXIT
    ready=false
    for attempt in {1..30}; do
      kill -0 "$forward_pid"
      if curl --fail --silent --max-time 2 http://127.0.0.1:18081/healthz >/dev/null; then ready=true; break; fi
      sleep 2
    done
    test "$ready" = true
    printf '\nApplication version:\n'
    curl --fail --silent --show-error --max-time 15 http://127.0.0.1:18081/version
    printf '\nUploading sample.png to POST /img:\n'
    curl --fail --silent --show-error --max-time 30 \
      -F "image=@$project/mvp/sample.png;type=image/png" http://127.0.0.1:18081/img > "$state/sample-ascii.txt"
    curl --fail --silent --show-error --max-time 30 \
      -F "image=@$project/mvp/sample-inverted.png;type=image/png" http://127.0.0.1:18081/img > "$state/inverted-ascii.txt"
    python3 - "$state" <<'PY'
import pathlib, sys
state=pathlib.Path(sys.argv[1])
outputs=[(state/name).read_text() for name in ('sample-ascii.txt','inverted-ascii.txt')]
for output in outputs:
    assert len(output.splitlines()) >= 4, 'Expected multiline ASCII art'
    assert output.strip(), 'Empty conversion'
    assert all(c in '\r\n\t' or 32 <= ord(c) <= 126 for c in output), 'Unexpected non-ASCII output'
    assert '<html' not in output.lower() and '<!doctype' not in output.lower()
assert outputs[0] != outputs[1], 'Different inputs returned identical output'
print(outputs[0])
print('PASS: two PNG uploads returned distinct multiline ASCII output')
PY
    sleep 5
    ;;
esac
