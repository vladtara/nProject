#!/usr/bin/env bash
set -euo pipefail
umask 077

repo=$(git rev-parse --show-toplevel)
project="$repo/Monitoring"
tools_dir="$project/.tools"
test "${CODESPACES:-}" = true || { echo 'Run this installer inside the monitoring Codespace.' >&2; exit 1; }
test "$(uname -sm)" = 'Linux x86_64'
for tool in curl tar sha256sum install python3 docker; do command -v "$tool" >/dev/null; done
docker info >/dev/null
mkdir -p "$tools_dir/downloads" "$tools_dir/bin" "$project/.state"

download() {
  local name=$1 url=$2 sha=$3 path="$tools_dir/downloads/$1"
  if [ -f "$path" ] && printf '%s  %s\n' "$sha" "$path" | sha256sum --check --status; then return; fi
  curl --fail --silent --show-error --location --retry 3 "$url" -o "$path.part"
  printf '%s  %s\n' "$sha" "$path.part" | sha256sum --check
  mv "$path.part" "$path"
}

download rune.tar.gz https://github.com/rune-task-runner/rune/releases/download/v0.10.0/rune_0.10.0_linux_amd64.tar.gz 0f1446787d8bc0d9736df1c859609bd5a2aa88664f68f5147e9416500fa1d43f
download tenv.tar.gz https://github.com/tofuutils/tenv/releases/download/v4.16.9/tenv_v4.16.9_Linux_x86_64.tar.gz c64ce2de9a9b49b1307d0bb43ac38b20b878046e997672962258d4088a3d7d13
download helm.tar.gz https://get.helm.sh/helm-v4.3.2-linux-amd64.tar.gz d1c0278d46beab79582d7e50f5b3dc206944ba8e577cde618513fd07daa53983
download kubectl https://dl.k8s.io/release/v1.36.4/bin/linux/amd64/kubectl 8b8f088da2dab964f853b38464033b1be15ede2839eca751482357c45abdd05a
download kind https://github.com/kubernetes-sigs/kind/releases/download/v0.33.0/kind-linux-amd64 aee6151561422756b764a4ae28e7f44cda5af5a9eead3cc9985112b1de8d8e0d

if ! "$tools_dir/bin/rune" --version 2>/dev/null | grep -q '0\.10\.0'; then
  tar -xzf "$tools_dir/downloads/rune.tar.gz" -C "$tools_dir/bin" rune
fi
if [ ! -x "$tools_dir/bin/tofu" ] || ! "$tools_dir/bin/tenv" --version 2>/dev/null | grep -q 'v4\.16\.9'; then
  tar -xzf "$tools_dir/downloads/tenv.tar.gz" -C "$tools_dir/bin" tenv tofu
fi
if ! "$tools_dir/bin/helm" version --short 2>/dev/null | grep -q 'v4\.3\.2'; then
  tar -xzf "$tools_dir/downloads/helm.tar.gz" -C "$tools_dir/downloads" linux-amd64/helm
  install -m 755 "$tools_dir/downloads/linux-amd64/helm" "$tools_dir/bin/helm"
fi
for tool in kubectl kind; do
  if ! cmp -s "$tools_dir/downloads/$tool" "$tools_dir/bin/$tool"; then
    install -m 755 "$tools_dir/downloads/$tool" "$tools_dir/bin/$tool"
  fi
done

export PATH="$tools_dir/bin:$PATH"
export TENV_ROOT="$tools_dir/tenv"
export TOFUENV_TOFU_VERSION
TOFUENV_TOFU_VERSION=$(cat "$project/.opentofu-version")
if ! tofu version >/dev/null 2>&1; then tenv tofu install "$TOFUENV_TOFU_VERSION"; fi
rune --version
tenv --version
tofu version
helm version --short
kind version
kubectl version --client
