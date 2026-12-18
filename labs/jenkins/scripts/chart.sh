#!/usr/bin/env bash
set -euo pipefail
version=5.15.18
if [[ ! -s .state/jenkins.tgz ]]; then
  curl -fsSL --retry 4 --connect-timeout 15 "https://github.com/jenkinsci/helm-charts/releases/download/jenkins-$version/jenkins-$version.tgz" -o .state/jenkins.tgz
fi
echo 'e9ae70f75db4194e9caba55c4c29f04240704e80130b2bfe7dd599052f6c7bc5  .state/jenkins.tgz' | sha256sum -c -
.tools/helm push .state/jenkins.tgz "oci://127.0.0.1:$1/charts" --plain-http
