#!/usr/bin/env bash
set -euo pipefail
umask 077

repo=$(git rev-parse --show-toplevel)
cd "$repo"
project="$repo/AsciiArtify"
state="$project/.state/argocd"
tools_dir="$project/.tools"
evidence="$project/doc/evidence"
script="$repo/.docs/scripts/2026-12-06-argocd-remote.sh"
export PATH="$tools_dir:$PATH"
export KUBECONFIG="$state/kubeconfig"
export LC_ALL=C.UTF-8 LANG=C.UTF-8
cluster=asciiartify-argocd
mode=${1:-setup}
test "${CODESPACES:-}" = true
test "$(uname -sm)" = 'Linux x86_64'

run() {
  printf '\n$ '; printf '%q ' "$@"; printf '\n'
  "$@"
}

download() {
  local name=$1 url=$2 checksum=$3
  if [ -f "$tools_dir/$name" ] && printf '%s  %s\n' "$checksum" "$tools_dir/$name" | sha256sum --check --status; then
    return
  fi
  curl --fail --location --retry 3 "$url" -o "$tools_dir/$name.part"
  printf '%s  %s\n' "$checksum" "$tools_dir/$name.part" | sha256sum --check
  mv "$tools_dir/$name.part" "$tools_dir/$name"
}

forward() {
  # Do not silently reuse an unrelated process occupying either demo port.
  if curl --silent --fail --max-time 2 "http://127.0.0.1:8080/healthz" >/dev/null; then
    test -s "$state/forward.pid"
    pid=$(cat "$state/forward.pid")
    kill -0 "$pid"
    tr '\0' ' ' < "/proc/$pid/cmdline" | grep -q 'port-forward service/argocd-server 8080:80'
    return
  fi
  nohup kubectl -n argocd port-forward service/argocd-server 8080:80 --address 0.0.0.0 \
    > "$state/forward.log" 2>&1 < /dev/null &
  printf '%s\n' "$!" > "$state/forward.pid"
  for attempt in {1..60}; do
    if curl --silent --fail --max-time 2 http://127.0.0.1:8080/healthz >/dev/null; then return; fi
    sleep 2
  done
  cat "$state/forward.log" >&2
  return 1
}

case "$mode" in
  setup)
    docker info >/dev/null
    mkdir -p "$state" "$tools_dir" "$evidence"
    download k3d https://github.com/k3d-io/k3d/releases/download/v5.9.0/k3d-linux-amd64 06d8f25bc3a971c4eb29e0ff08429b180402db0f4dec838c9eac427e296800a0
    download kubectl https://dl.k8s.io/release/v1.36.0/bin/linux/amd64/kubectl 123d8c8844f46b1244c547fffb3c17180c0c26dac9890589fe7e67763298748e
    download argocd https://github.com/argoproj/argo-cd/releases/download/v3.6.4/argocd-linux-amd64 918edd91b3e2d5444fc0c682336707cf3fd9eca73bb80a95b890a46494ebef7c
    download agg https://github.com/asciinema/agg/releases/download/v1.9.0/agg-x86_64-unknown-linux-musl ddcbf6ca044c8ac3a434dcb9ee89fb9e3be87209982b7c2adb55f782e8f0f390
    download argocd-install.yaml https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.4/manifests/install.yaml e26d1a14dac27b38af2929a6936954da00f00d4b9721acae37d2fd1c59b2f88d
    chmod 755 "$tools_dir/"{k3d,kubectl,argocd,agg}
    if [ ! -x "$tools_dir/poc-venv/bin/python" ]; then python3 -m venv "$tools_dir/poc-venv"; fi
    if ! "$tools_dir/poc-venv/bin/python" -c 'import importlib.metadata; assert importlib.metadata.version("asciinema") == "2.4.0"' 2>/dev/null; then
      "$tools_dir/poc-venv/bin/python" -m pip install asciinema==2.4.0
    fi
    if docker container inspect "k3d-$cluster-server-0" >/dev/null 2>&1; then
      test -f "$state/cluster-owned"
      run k3d cluster start "$cluster" --wait
    else
      touch "$state/cluster-owned"
      run k3d cluster create "$cluster" --servers 1 --agents 1 \
        --image rancher/k3s:v1.36.0-k3s1 --api-port 127.0.0.1:6550 \
        --kubeconfig-update-default=false --kubeconfig-switch-context=false \
        --wait --timeout 180s
    fi
    k3d kubeconfig get "$cluster" > "$KUBECONFIG"
    run kubectl wait --for=condition=Ready nodes --all --timeout=180s
    if ! kubectl get namespace argocd >/dev/null 2>&1; then kubectl create namespace argocd; fi
    cluster_uid=$(kubectl get namespace kube-system -o jsonpath='{.metadata.uid}')
    if [ ! -f "$state/argocd-installed" ] || [ "$(cat "$state/argocd-installed")" != "$cluster_uid" ]; then
      run kubectl -n argocd apply --server-side --field-manager=asciiartify-install -f "$tools_dir/argocd-install.yaml"
      printf '%s\n' "$cluster_uid" > "$state/argocd-installed"
    fi
    previous=$(kubectl -n argocd get cm argocd-cmd-params-cm -o jsonpath='{.data.server\.insecure}')
    run kubectl apply --server-side --field-manager=asciiartify-access -f "$project/poc/access.yaml"
    if [ "$previous" != true ]; then kubectl -n argocd rollout restart deployment/argocd-server; fi
    run kubectl -n argocd rollout status deployment --timeout=600s
    run kubectl -n argocd rollout status statefulset/argocd-application-controller --timeout=600s
    if [ ! -s "$state/qa-password" ]; then
      python3 -c 'import secrets; print(secrets.token_urlsafe(24))' > "$state/qa-password"
    fi
    if [ -z "$(kubectl -n argocd get secret argocd-secret -o jsonpath='{.data.accounts\.qa\.password}')" ]; then
      python3 - "$state" <<'PY'
import datetime, json, pathlib, re, subprocess, sys
state = pathlib.Path(sys.argv[1])
output = subprocess.check_output(['argocd', 'account', 'bcrypt'], input=state.joinpath('qa-password').read_bytes()).decode().strip()
hashed = output.removeprefix('Password: ').strip()
assert re.fullmatch(r'\$2[aby]\$\d{2}\$[./A-Za-z0-9]{53}', hashed), 'Unexpected bcrypt output'
patch = {'stringData': {'accounts.qa.password': hashed, 'accounts.qa.passwordMtime': datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')}}
state.joinpath('qa-secret-patch.json').write_text(json.dumps(patch))
PY
      kubectl -n argocd patch secret argocd-secret --type merge --patch-file "$state/qa-secret-patch.json" >/dev/null
    fi
    run kubectl apply -f "$project/poc/application.yaml"
    forward
    printf 'UI backend: http://localhost:8080\n'
    ;;
  verify)
    test -f "$state/cluster-owned"
    run kubectl get nodes -o wide
    run kubectl wait --for=condition=Ready nodes --all --timeout=180s
    run kubectl -n argocd get pods
    run kubectl -n argocd rollout status deployment --timeout=600s
    run kubectl -n argocd rollout status statefulset/argocd-application-controller --timeout=600s
    run kubectl -n argocd wait application/asciiartify-hello --for=jsonpath='{.status.sync.status}'=Synced --timeout=300s
    run kubectl -n argocd wait application/asciiartify-hello --for=jsonpath='{.status.health.status}'=Healthy --timeout=300s
    run kubectl -n asciiartify rollout status deployment/hello --timeout=180s
    forward
    printf '\nChecking the UI, unauthenticated API denial and QA login without showing credentials.\n'
    python3 - "$state" <<'PY'
import json, pathlib, sys, urllib.error, urllib.request
base = 'http://127.0.0.1:8080'
def request(path, data=None, token=None):
    headers = {'Content-Type': 'application/json'}
    if token:
        headers['Authorization'] = 'Bearer ' + token
    req = urllib.request.Request(base + path, data=json.dumps(data).encode() if data is not None else None, headers=headers)
    return urllib.request.urlopen(req, timeout=15).read()
assert b'<title>Argo CD</title>' in request('/')
print('Argo CD UI HTML: PASS')
try:
    request('/api/v1/applications')
except urllib.error.HTTPError as error:
    assert error.code in (401, 403), error.code
else:
    raise AssertionError('Anonymous API access was allowed')
print('Anonymous application API denied: PASS')
password = pathlib.Path(sys.argv[1], 'qa-password').read_text().strip()
token = json.loads(request('/api/v1/session', {'username': 'qa', 'password': password}))['token']
app = json.loads(request('/api/v1/applications/asciiartify-hello', token=token))
assert app['status']['sync']['status'] == 'Synced'
assert app['status']['health']['status'] == 'Healthy'
print('QA login and application access: PASS')
print('Git revision:', app['status']['sync']['revision'])
PY
    kubectl -n asciiartify port-forward service/hello 18080:80 --address 127.0.0.1 > "$state/hello-forward.log" 2>&1 &
    hello_pid=$!
    trap 'kill "$hello_pid" 2>/dev/null || true' EXIT
    response=''
    for attempt in {1..30}; do
      if response=$(curl --fail --silent --max-time 3 'http://127.0.0.1:18080/echo?msg=Hello%20World%20from%20AsciiArtify'); then break; fi
      sleep 2
    done
    test "$response" = 'Hello World from AsciiArtify'
    printf '\nApplication HTTP: %s\n' "$response"
    printf 'PASS: nodes, Argo CD, UI, authentication, Git sync, application HTTP\n'
    printf 'Verified at: %s\nCodespace: %s\n' "$(date -u +%FT%TZ)" "$CODESPACE_NAME" > "$state/verified"
    ;;
  record)
    test -f "$state/argocd-installed"
    # A unique marker checks the child status independently of asciinema's exit code.
    run_id=$(date -u +%Y%m%dT%H%M%S)-$$
    printf -v command 'bash %q verify && cp %q %q' "$script" "$state/verified" "$state/$run_id.passed"
    "$tools_dir/poc-venv/bin/asciinema" rec --overwrite --quiet --cols 110 --rows 32 \
      --title 'AsciiArtify: Argo CD on k3d in GitHub Codespaces' \
      --command "$command" "$evidence/argocd-demo.cast"
    test -f "$state/$run_id.passed"
    agg --speed 1 --idle-time-limit 2 "$evidence/argocd-demo.cast" "$evidence/argocd-demo.gif"
    cp "$state/$run_id.passed" "$evidence/argocd-result.txt"
    ;;
  *) printf 'Usage: bash %s {setup|verify|record}\n' "$script" >&2; exit 2 ;;
esac
