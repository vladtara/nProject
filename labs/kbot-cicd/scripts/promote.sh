#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
export GOOS=linux GOARCH=amd64 HELM="$PWD/labs/kbot-cicd/.tools/helm"
[[ $IMAGE_ID =~ ^sha256:[a-f0-9]{64}$ && $(git rev-parse HEAD) == "$GITHUB_SHA" ]]
make chart
git add -- labs/kbot-cicd/helm/{Chart,values}.yaml
if ! git diff --cached --quiet; then
  git -c user.name='github-actions[bot]' -c user.email='41898282+github-actions[bot]@users.noreply.github.com' \
    commit -m "Deploy $(make -s image-ref)"
  # A stale run cannot force an older image over a newer push.
  git push origin HEAD:refs/heads/develop
fi
printf 'revision=%s\n' "$(git rev-parse HEAD)" >> "$GITHUB_OUTPUT"
