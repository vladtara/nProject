#!/usr/bin/env bash
set -euo pipefail
umask 077

repo=$(git rev-parse --show-toplevel)
cd "$repo"
state="$repo/AsciiArtify/.state/argocd"
launcher=.docs/scripts/2026-12-06-argocd-codespace.sh
remote_script=.docs/scripts/2026-12-06-argocd-remote.sh
visibility=${1:-private}
case "$visibility" in
  private|public) ;;
  *) printf 'Usage: bash %s [private|public]\n' "$launcher" >&2; exit 2 ;;
esac

for tool in gh git tar curl python3; do command -v "$tool" >/dev/null; done
gh_write() {
  test "$(git config user.name)" = vladtara
  gh auth status >&2
  if [ "$(gh api user --jq .login)" != vladtara ]; then
    gh auth switch --user vladtara >&2
  fi
  gh auth status >&2
  test "$(gh api user --jq .login)" = vladtara
  gh "$@"
}
mkdir -p "$state" "$repo/AsciiArtify/doc/evidence"

# The receipt makes retries resume this instance instead of creating another one.
if [ ! -s "$state/codespace-name" ]; then
  existing=$(gh api --paginate /user/codespaces --jq '.codespaces[] | select(.repository.full_name == "vladtara/nProject" and .display_name == "asciiartify-argocd-poc") | .name')
  if [ -n "$existing" ]; then
    printf 'An instance with this display name exists. Check it before retrying:\n%s\n' "$existing" >&2
    exit 1
  fi
  gh_write codespace create --repo vladtara/nProject --branch main \
    --display-name asciiartify-argocd-poc --machine basicLinux32gb \
    --idle-timeout 30m --retention-period 168h --default-permissions > "$state/codespace-name"
fi
codespace=$(cat "$state/codespace-name")
[[ "$codespace" =~ ^[a-z0-9-]+$ ]]
test "$(gh api "/user/codespaces/$codespace" --jq .repository.full_name)" = vladtara/nProject
printf 'Using Codespace: %s\n' "$codespace"

ready=false
for attempt in {1..90}; do
  status=$(gh api "/user/codespaces/$codespace" --jq .state)
  case "$status" in
    Available) ready=true; break ;;
    Shutdown)
      gh_write api --method POST "/user/codespaces/$codespace/start" >/dev/null
      ;;
    Failed|Deleted) printf 'Codespace state: %s\n' "$status" >&2; exit 1 ;;
  esac
  sleep 10
done
test "$ready" = true

# Copy only reviewed inputs, never local kubeconfigs, credentials or tool caches.
tar -czf "$state/input.tar.gz" "$remote_script" AsciiArtify/poc
gh_write codespace cp -c "$codespace" "$state/input.tar.gz" remote:/tmp/asciiartify-argocd-input.tar.gz
gh_write codespace ssh -c "$codespace" -- \
  'cd /workspaces/nProject && tar -xzf /tmp/asciiartify-argocd-input.tar.gz && bash .docs/scripts/2026-12-06-argocd-remote.sh setup'

# Keep the initial deployment private until login and GitOps checks pass.
gh_write codespace ports visibility 8080:private -c "$codespace"
gh_write codespace ssh -c "$codespace" -- \
  'cd /workspaces/nProject && bash .docs/scripts/2026-12-06-argocd-remote.sh record'
for artifact in argocd-demo.cast argocd-demo.gif argocd-result.txt; do
  gh_write codespace cp -c "$codespace" \
    "remote:/workspaces/nProject/AsciiArtify/doc/evidence/$artifact" \
    "$repo/AsciiArtify/doc/evidence/$artifact"
done
gh_write codespace ports visibility "8080:$visibility" -c "$codespace"
url="https://$codespace-8080.app.github.dev"
if [ "$visibility" = public ]; then
  curl --fail --silent --show-error --retry 10 --retry-all-errors --retry-delay 3 \
    --max-time 15 "$url/" > "$state/public-ui.html"
  python3 - "$state/public-ui.html" <<'PY'
import pathlib, sys
assert '<title>Argo CD</title>' in pathlib.Path(sys.argv[1]).read_text()
print('Public HTTPS login page: PASS')
PY
fi
printf 'Codespace: %s\nUI: %s\nVisibility: %s\n' "$codespace" "$url" "$visibility" \
  | tee "$repo/AsciiArtify/doc/evidence/argocd-access.txt"
printf 'QA credentials stay in the Codespace: AsciiArtify/.state/argocd/qa-password\n'
