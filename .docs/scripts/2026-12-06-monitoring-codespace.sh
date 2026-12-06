#!/usr/bin/env bash
set -euo pipefail
umask 077

repo=$(git rev-parse --show-toplevel)
cd "$repo"
state="$repo/Monitoring/.state"
mode=${1:-prepare}
case "$mode" in prepare|deploy) ;; *) echo 'Usage: monitoring-codespace.sh [prepare|deploy]' >&2; exit 2 ;; esac
for tool in git gh tar python3; do command -v "$tool" >/dev/null; done

identity() {
  test "$(git config user.name)" = vladtara
  gh auth status >&2
  if [ "$(gh api user --jq .login)" != vladtara ]; then gh auth switch --user vladtara >&2; fi
  gh auth status >&2
  test "$(gh api user --jq .login)" = vladtara
}
gh_write() { identity; gh "$@"; }
mkdir -p "$state"

if [ ! -s "$state/codespace-name" ]; then
  test "$mode" = prepare || { echo 'Run prepare first.' >&2; exit 1; }
  existing=$(gh api --paginate /user/codespaces --jq '.codespaces[] | select(.repository.full_name == "vladtara/nProject" and .display_name == "monitoring-kind-lab") | .name')
  if [ -n "$existing" ]; then
    printf 'An instance already exists without a local receipt. Review it before retrying: %s\n' "$existing" >&2
    exit 1
  fi
  gh_write codespace create --repo vladtara/nProject --branch main \
    --display-name monitoring-kind-lab --machine standardLinux32gb \
    --idle-timeout 30m --retention-period 168h --default-permissions > "$state/codespace-name"
fi
codespace=$(cat "$state/codespace-name")
[[ "$codespace" =~ ^[a-z0-9-]+$ ]]
test "$(gh api "/user/codespaces/$codespace" --jq .repository.full_name)" = vladtara/nProject
test "$(gh api "/user/codespaces/$codespace" --jq .display_name)" = monitoring-kind-lab
ready=false
for attempt in {1..90}; do
  status=$(gh api "/user/codespaces/$codespace" --jq .state)
  case "$status" in
    Available) ready=true; break ;;
    Shutdown) gh_write api --method POST "/user/codespaces/$codespace/start" >/dev/null ;;
    Failed|Deleted) printf 'Codespace state: %s\n' "$status" >&2; exit 1 ;;
  esac
  sleep 10
done
test "$ready" = true

if [ "$mode" = prepare ]; then
  git ls-files --cached --others --exclude-standard Monitoring > "$state/input-files"
  printf '%s\n' .docs/scripts/2026-12-06-monitoring-{codespace,tools,stack,access,registry-test}.sh >> "$state/input-files"
  tar -czf "$state/input.tar.gz" -T "$state/input-files"
  # This old gh version needs legacy scp for fixed, trusted remote paths.
  gh_write codespace cp -e -c "$codespace" "$state/input.tar.gz" remote:/tmp/monitoring-input.tar.gz
  gh_write codespace ssh -c "$codespace" -- \
    'cd /workspaces/nProject && tar -xzf /tmp/monitoring-input.tar.gz && bash .docs/scripts/2026-12-06-monitoring-tools.sh'
else
  gh_write codespace ssh -c "$codespace" -- \
    'cd /workspaces/nProject/Monitoring && .tools/bin/rune up'
fi
printf 'Codespace: https://github.com/codespaces/%s\n' "$codespace"
printf 'Open the Codespace Ports panel to forward private ports 3001 and 8080.\n'
