#!/usr/bin/env bash
set -euo pipefail
umask 077

repo=$(git rev-parse --show-toplevel)
project="$repo/AsciiArtify"
tools_dir="$project/.tools"
state="$project/.state"
script="$repo/.docs/scripts/2026-12-06-asciiartify-lab.sh"
helper_image=quay.io/projectquay/golang:1.26@sha256:d5acf07940fb5e6e2d07542abd853cece623d95ffd364769ec825aab5471d3b8
mode=${1:-all}

run() {
  printf '\n$ '
  printf '%q ' "$@"
  printf '\n'
  "$@"
}

download() {
  local name=$1 url=$2 checksum=$3
  if [ -x "$tools_dir/$name" ] && printf '%s  %s\n' "$checksum" "$tools_dir/$name" | sha256sum --check --status; then
    return
  fi
  curl --fail --location --retry 3 "$url" -o "$tools_dir/$name.download"
  printf '%s  %s\n' "$checksum" "$tools_dir/$name.download" | sha256sum --check
  chmod 755 "$tools_dir/$name.download"
  mv "$tools_dir/$name.download" "$tools_dir/$name"
}

setup() {
  test "$(uname -sm)" = 'Linux x86_64'
  mkdir -p "$tools_dir" "$state/home" "$project/doc/evidence"
  download minikube https://github.com/kubernetes/minikube/releases/download/v1.39.0/minikube-linux-amd64 b738496da01be06bbaf80c688f57ce25acd3849fbb518155f3a88e03ef555aa4
  download kind https://github.com/kubernetes-sigs/kind/releases/download/v0.33.0/kind-linux-amd64 aee6151561422756b764a4ae28e7f44cda5af5a9eead3cc9985112b1de8d8e0d
  download k3d https://github.com/k3d-io/k3d/releases/download/v5.9.0/k3d-linux-amd64 06d8f25bc3a971c4eb29e0ff08429b180402db0f4dec838c9eac427e296800a0
  download kubectl https://dl.k8s.io/release/v1.36.0/bin/linux/amd64/kubectl 123d8c8844f46b1244c547fffb3c17180c0c26dac9890589fe7e67763298748e
  download agg https://github.com/asciinema/agg/releases/download/v1.9.0/agg-x86_64-unknown-linux-musl ddcbf6ca044c8ac3a434dcb9ee89fb9e3be87209982b7c2adb55f782e8f0f390
  if ! sudo -n docker image inspect "$helper_image" >/dev/null 2>&1; then
    sudo -n docker pull "$helper_image"
  fi
}

inside() {
  local action=$1
  # A temporary process group grants socket access without changing host accounts.
  sudo -n docker run --rm --network host \
    --user "$(id -u):$(stat -c %g /var/run/docker.sock)" \
    --volume "$repo:$repo" \
    --volume /var/run/docker.sock:/var/run/docker.sock \
    --volume /usr/bin/docker:/usr/bin/docker:ro \
    --volume /etc/passwd:/etc/passwd:ro \
    --workdir "$repo" \
    --env "HOME=$state/home" \
    --env "PATH=$tools_dir:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin" \
    --env "MINIKUBE_HOME=$state/minikube" \
    --env "KUBECONFIG=$state/$action.kubeconfig" \
    --env KIND_EXPERIMENTAL_PROVIDER=docker \
    "$helper_image" bash "$script" "inside-$action"
}

check_http() {
  local url=$1 response='' attempt
  for attempt in {1..30}; do
    if response=$(curl --fail --silent --show-error --max-time 3 "$url" 2>/dev/null) && [ "$response" = 'Hello World from AsciiArtify' ]; then
      printf '%s\n' "$response"
      return
    fi
    sleep 2
  done
  printf 'Hello World check failed: %s\n' "$url" >&2
  return 1
}

check_application() {
  run kubectl wait --for=condition=Ready nodes --all --timeout=180s
  run kubectl get nodes -o wide
  run kubectl apply -f "$project/demo/hello.yaml"
  run kubectl -n asciiartify rollout status deployment/hello --timeout=180s
  kubectl -n asciiartify port-forward service/hello 18080:80 --address 127.0.0.1 > "$state/port-forward.log" 2>&1 &
  forward_pid=$!
  trap 'kill "$forward_pid" 2>/dev/null || true; wait "$forward_pid" 2>/dev/null || true' EXIT
  run check_http 'http://127.0.0.1:18080/echo?msg=Hello%20World%20from%20AsciiArtify'
  run kubectl -n asciiartify scale deployment/hello --replicas=2
  run kubectl -n asciiartify rollout status deployment/hello --timeout=180s
  run kubectl -n asciiartify get pods,service -o wide
  kill "$forward_pid"
  wait "$forward_pid" 2>/dev/null || true
  trap - EXIT
}

case "$mode" in
  inside-minikube)
    run minikube version
    if [ ! -f "$state/minikube-owned" ]; then
      if docker container inspect asciiartify-minikube >/dev/null 2>&1; then
        printf 'Refusing to reuse a minikube cluster not created by this lab.\n' >&2
        exit 1
      fi
      touch "$state/minikube-owned"
    fi
    run minikube start --profile asciiartify-minikube --driver docker \
      --kubernetes-version v1.36.0 --nodes 2 --cpus 2 --memory 2048 --wait-timeout 180s
    check_application
    run minikube status --profile asciiartify-minikube
    run minikube delete --profile asciiartify-minikube
    touch "$state/minikube-complete"
    ;;
  inside-kind)
    run kind version
    if ! kind get clusters | grep -qx asciiartify-kind; then
      touch "$state/kind-owned"
      run kind create cluster --name asciiartify-kind --config "$project/demo/kind.yaml" \
        --image kindest/node:v1.36.4@sha256:099e049362a1526b2db71494e1947aae99bd16290d7c895f2b7ea312e3cbfaed \
        --kubeconfig "$KUBECONFIG" --wait 180s
    elif [ ! -f "$state/kind-owned" ]; then
      printf 'Refusing to reuse a kind cluster not created by this lab.\n' >&2
      exit 1
    fi
    check_application
    run kind delete cluster --name asciiartify-kind
    touch "$state/kind-complete"
    ;;
  inside-k3d)
    run k3d version
    if ! k3d cluster list --no-headers | awk '{print $1}' | grep -qx asciiartify-k3d; then
      touch "$state/k3d-owned"
      run k3d cluster create asciiartify-k3d --servers 1 --agents 1 \
        --image rancher/k3s:v1.36.0-k3s1 --api-port 127.0.0.1:6550 \
        --port '127.0.0.1:8088:80@loadbalancer' \
        --kubeconfig-update-default=false --kubeconfig-switch-context=false --wait --timeout 180s
    elif [ ! -f "$state/k3d-owned" ]; then
      printf 'Refusing to reuse a k3d cluster not created by this lab.\n' >&2
      exit 1
    fi
    k3d kubeconfig get asciiartify-k3d > "$KUBECONFIG"
    check_application
    run kubectl apply -f "$project/demo/ingress.yaml"
    run check_http 'http://127.0.0.1:8088/echo?msg=Hello%20World%20from%20AsciiArtify'
    pod=$(kubectl -n asciiartify get pods -l app=hello -o jsonpath='{.items[0].metadata.name}')
    run kubectl -n asciiartify delete pod "$pod"
    run kubectl -n asciiartify rollout status deployment/hello --timeout=120s
    run kubectl -n asciiartify get pods -o wide
    run check_http 'http://127.0.0.1:8088/echo?msg=Hello%20World%20from%20AsciiArtify'
    run k3d cluster delete asciiartify-k3d
    touch "$state/k3d-complete"
    ;;
  minikube|kind|k3d)
    inside "$mode"
    ;;
  all)
    setup
    if [ ! -f "$state/minikube-complete" ]; then
      inside minikube 2>&1 | tee "$project/doc/evidence/minikube.txt"
    fi
    if [ ! -f "$state/kind-complete" ]; then
      inside kind 2>&1 | tee "$project/doc/evidence/kind.txt"
    fi
    cast="$project/demo/k3d-demo.cast"
    if [ -f "$cast" ] && [ ! -f "$state/k3d-complete" ]; then
      mv "$cast" "$state/k3d-failed-$(date -u +%Y%m%dT%H%M%SZ).cast"
    fi
    if [ ! -f "$cast" ]; then
      printf -v demo_command 'bash %q k3d' "$script"
      uv tool run --from asciinema==2.4.0 asciinema rec --command "$demo_command" \
        --cols 110 --rows 30 --idle-time-limit 2 "$cast"
    fi
    test -f "$state/k3d-complete"
    if [ ! -f "$project/demo/k3d-demo.gif" ] || [ "$cast" -nt "$project/demo/k3d-demo.gif" ]; then
      "$tools_dir/agg" --speed 2 --idle-time-limit 1 "$cast" "$project/demo/k3d-demo.gif"
    fi
    ;;
  *)
    printf 'Usage: bash %s [all|minikube|kind|k3d]\n' "$script" >&2
    exit 2
    ;;
esac
