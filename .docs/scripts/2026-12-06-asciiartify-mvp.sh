#!/usr/bin/env bash
set -euo pipefail
umask 077

repo=$(git rev-parse --show-toplevel)
cd "$repo"
state="$repo/AsciiArtify/.state/mvp"
checkout="$state/go-demo-app"
evidence="$repo/AsciiArtify/doc/evidence"
script="$repo/.docs/scripts/2026-12-06-asciiartify-mvp.sh"
remote_script=.docs/scripts/2026-12-06-asciiartify-mvp-remote.sh
fork_url=https://github.com/vladtara/go-demo-app.git
mode=${1:-help}
case "$mode" in
  prepare|deploy|product|sync|record-product|record-sync) ;;
  *) printf 'Usage: bash %s {prepare|deploy|record-product|record-sync}\n' "$script"; exit 2 ;;
esac

identity() {
  test "$(git config user.name)" = vladtara
  gh auth status >&2
  if [ "$(gh api user --jq .login)" != vladtara ]; then gh auth switch --user vladtara >&2; fi
  gh auth status >&2
  test "$(gh api user --jq .login)" = vladtara
}

gh_write() { identity; gh "$@"; }

git_auth() {
  git -c credential.helper= -c 'credential.helper=!gh auth git-credential' "$@"
}

check_checkout() {
  test -d "$checkout/.git"
  test "$(git -C "$checkout" remote get-url origin)" = "$fork_url"
  test "$(git -C "$checkout" branch --show-current)" = main
  test -z "$(git -C "$checkout" status --porcelain)"
  git_auth -C "$checkout" fetch origin main
  git -C "$checkout" merge --ff-only origin/main
}

connect() {
  test -s "$repo/AsciiArtify/.state/argocd/codespace-name"
  codespace=$(cat "$repo/AsciiArtify/.state/argocd/codespace-name")
  [[ "$codespace" =~ ^[a-z0-9-]+$ ]]
  test "$(gh api "/user/codespaces/$codespace" --jq .repository.full_name)" = vladtara/nProject
  if [ "$(gh api "/user/codespaces/$codespace" --jq .state)" != Available ]; then
    printf 'Run the approved PoC launcher first; its Codespace must be available.\n' >&2
    exit 1
  fi
}

remote() {
  local action=$1 revision=${2:-} replicas=${3:-}
  [[ "$action" =~ ^(deploy|product|wait-sync)$ ]]
  [[ -z "$revision" || "$revision" =~ ^[a-f0-9]{40}$ ]]
  [[ -z "$replicas" || "$replicas" =~ ^[12]$ ]]
  gh_write codespace ssh -c "$codespace" -- \
    "cd /workspaces/nProject && bash $remote_script $action $revision $replicas"
}

case "$mode" in
  prepare)
    identity
    if ! gh api repos/vladtara/go-demo-app > /dev/null 2>&1; then
      gh_write repo fork den-vasyliev/go-demo-app --clone=false --remote=false
    fi
    test "$(gh api repos/vladtara/go-demo-app --jq .parent.full_name)" = den-vasyliev/go-demo-app
    test "$(gh api repos/vladtara/go-demo-app --jq .default_branch)" = main
    mkdir -p "$state"
    if [ ! -d "$checkout" ]; then git_auth clone --branch main "$fork_url" "$checkout"; fi
    check_checkout
    target="$checkout/deploy/asciiartify/workload.yaml"
    if [ -f "$target" ]; then
      python3 - "$repo/AsciiArtify/mvp/workload.yaml" "$target" <<'PY'
import pathlib, sys
baseline, existing = (pathlib.Path(p).read_text() for p in sys.argv[1:])
assert existing in (baseline, baseline.replace('  replicas: 1\n', '  replicas: 2\n', 1)), 'Existing deployment differs; review it instead of overwriting it'
PY
    else
      mkdir -p "$(dirname "$target")"
      cp "$repo/AsciiArtify/mvp/workload.yaml" "$target"
      git -C "$checkout" add deploy/asciiartify/workload.yaml
      git -C "$checkout" -c user.name="$(git config user.name)" -c user.email="$(git config user.email)" \
        commit -m 'Add image conversion deployment for AsciiArtify'
    fi
    identity
    git_auth -C "$checkout" push origin main
    git -C "$checkout" rev-parse HEAD > "$state/prepared-revision"
    ;;
  deploy)
    test -s "$state/prepared-revision"
    check_checkout
    connect
    tar -czf "$state/input.tar.gz" "$remote_script" AsciiArtify/mvp
    gh_write codespace cp -e -c "$codespace" "$state/input.tar.gz" remote:/tmp/asciiartify-mvp-input.tar.gz
    gh_write codespace ssh -c "$codespace" -- \
      'cd /workspaces/nProject && tar -xzf /tmp/asciiartify-mvp-input.tar.gz'
    remote deploy
    replicas=$(sed -n 's/^  replicas: \([12]\)$/\1/p' "$checkout/deploy/asciiartify/workload.yaml")
    test -n "$replicas"
    remote wait-sync "$(git -C "$checkout" rev-parse HEAD)" "$replicas"
    ;;
  product)
    connect
    remote product
    ;;
  sync)
    check_checkout
    connect
    target="$checkout/deploy/asciiartify/workload.yaml"
    counts=$(python3 - "$repo/AsciiArtify/mvp/workload.yaml" "$target" <<'PY'
import pathlib, sys
baseline, current = (pathlib.Path(p).read_text() for p in sys.argv[1:])
assert baseline.count('  replicas: 1\n') == 1
if current == baseline:
    print('1 2')
elif current == baseline.replace('  replicas: 1\n', '  replicas: 2\n', 1):
    print('2 1')
else:
    raise SystemExit('Deployment differs from the reviewed replica configurations')
PY
)
    read -r before_count after_count <<< "$counts"
    before=$(git -C "$checkout" rev-parse HEAD)
    remote wait-sync "$before" "$before_count"
    python3 - "$target" "$before_count" "$after_count" <<'PY'
import pathlib, sys
target = pathlib.Path(sys.argv[1])
current = target.read_text()
old, new = (f'  replicas: {n}\n' for n in sys.argv[2:])
assert current.count(old) == 1
target.write_text(current.replace(old, new, 1))
PY
    git -C "$checkout" diff -- deploy/asciiartify/workload.yaml
    git -C "$checkout" add deploy/asciiartify/workload.yaml
    git -C "$checkout" -c user.name="$(git config user.name)" -c user.email="$(git config user.email)" \
      commit -m "Set AsciiArtify image conversion replicas to $after_count"
    after=$(git -C "$checkout" rev-parse HEAD)
    identity
    git_auth -C "$checkout" push origin main
    printf '\nPushed %s. Waiting for Argo CD polling and automatic sync.\n' "$after"
    remote wait-sync "$after" "$after_count"
    printf 'PASS: Git commit %s -> %s; ready replicas %s -> %s\n' "$before" "$after" "$before_count" "$after_count"
    printf '%s\n' "$after" > "$state/sync-revision"
    sleep 5
    ;;
  record-product|record-sync)
    command -v uv >/dev/null
    command -v ffmpeg >/dev/null
    test "$(uname -sm)" = 'Linux x86_64'
    connect
    action=${mode#record-}
    mkdir -p "$state" "$evidence" "$repo/AsciiArtify/.tools"
    if [ -s "$evidence/mvp-$action.cast" ] && [ -s "$evidence/mvp-$action.gif" ] && [ -s "$evidence/mvp-$action.mp4" ]; then
      printf 'Recording already exists: %s/mvp-%s.gif\n' "$evidence" "$action"
      exit 0
    fi
    agg="$repo/AsciiArtify/.tools/agg"
    checksum=ddcbf6ca044c8ac3a434dcb9ee89fb9e3be87209982b7c2adb55f782e8f0f390
    if [ ! -s "$agg" ] || ! printf '%s  %s\n' "$checksum" "$agg" | sha256sum --check --status 2>/dev/null; then
      gh_write codespace cp -e -c "$codespace" remote:/workspaces/nProject/AsciiArtify/.tools/agg "$agg"
      printf '%s  %s\n' "$checksum" "$agg" | sha256sum --check
      chmod 755 "$agg"
    fi
    run_id=$(date -u +%Y%m%dT%H%M%S)-$$
    cast="$state/$action-$run_id.cast"
    # Bash reads scripts incrementally, so record from a fixed copy.
    snapshot="$state/$run_id-launcher.sh"
    cp "$script" "$snapshot"
    printf -v command 'bash %q %q && touch %q' "$snapshot" "$action" "$state/$run_id.passed"
    uv --cache-dir "$state/uv-cache" tool run --from asciinema==2.4.0 asciinema rec \
      --quiet --cols 110 --rows 32 --title "AsciiArtify MVP: $action" --command "$command" "$cast"
    test -f "$state/$run_id.passed"
    "$agg" --speed 1 --idle-time-limit 2 "$cast" "$state/$action-$run_id.gif"
    ffmpeg -hide_banner -loglevel error -nostdin -y -i "$state/$action-$run_id.gif" \
      -vf 'scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p' -r 20 \
      -c:v libx264 -movflags +faststart "$state/$action-$run_id.mp4"
    cp "$cast" "$evidence/mvp-$action.cast"
    cp "$state/$action-$run_id.gif" "$evidence/mvp-$action.gif"
    cp "$state/$action-$run_id.mp4" "$evidence/mvp-$action.mp4"
    printf 'Recorded at: %s\nCodespace: %s\n' "$(date -u +%FT%TZ)" "$codespace" > "$evidence/mvp-$action-result.txt"
    if [ "$action" = sync ]; then cat "$state/sync-revision" >> "$evidence/mvp-$action-result.txt"; fi
    ;;
esac
