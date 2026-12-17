#!/usr/bin/env bash
source scripts/context.sh
case "$1" in 1.0.0|2.0.0) ;; *) exit 2 ;; esac
tag="localhost:5000/module5/version:v$1"
mkdir -p .state/build
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath -ldflags="-s -w -X main.version=$1" -o .state/build/version app/main.go
docker build -f app/Dockerfile -t "$tag" .state/build
docker push "$tag"
