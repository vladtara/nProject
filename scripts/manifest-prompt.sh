#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
prompt=$(awk -F ' \\| ' -v name="| $1" '$1 == name {print $2}' README.md)
[[ -n $prompt ]] || { echo "Choose an exact NAME from the portfolio." >&2; exit 2; }
# Keep the assistant separate from user credentials and Kubernetes contexts.
tmp=$(mktemp -d)
trap 'rm -r -- "$tmp"' EXIT
export HOME="$tmp" KUBECONFIG=/dev/null
timeout 90s kubectl-ai --quiet --llm-provider llamacpp --model qwen2.5-coder-3b-instruct \
  --trace-path "$tmp/trace" --max-iterations 1 \
  --prompt-template-file-path "$PWD/scripts/manifest-prompt.txt" "$prompt"
