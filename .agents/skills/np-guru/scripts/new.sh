#!/usr/bin/env bash
set -euo pipefail
slug=${1:-}
[[ $slug =~ ^[a-z][a-z0-9-]{0,34}[a-z0-9]$ ]] || {
  echo 'Choose a 2–36 character lowercase lab name with letters, digits and internal hyphens.' >&2
  exit 2
}
cd "$(dirname "$0")/.."
labs=../../../labs
mkdir -p "$labs"
target="$labs/$slug"
mkdir "$target"
cp -R assets/lab/. "$target/"
while IFS= read -r -d '' file; do
  sed -i "s/__LAB__/$slug/g" "$file"
done < <(grep -rlZ '__LAB__' "$target")
echo "Created labs/$slug. Customize bootstrap/, MAP.md, README.md, releases/ and scripts/test.sh."
