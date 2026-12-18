#!/usr/bin/env bash
# Compare the config digest used by the CRI across classic and containerd Docker stores.
set -euo pipefail
config=$(tar -xOzf "$1" manifest.json | jq -er '.[0].Config')
tar -xOzf "$1" "$config" | sha256sum | awk '{print "sha256:" $1}'
