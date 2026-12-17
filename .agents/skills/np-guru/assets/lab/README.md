# __LAB__

Run a local web service to verify the path from OpenTofu provisioning through Flux reconciliation to a successful HTTP request. See [the resource map](MAP.md).

## Requirements

Linux, Bash, Rune, Docker, kubectl, Flux CLI 2.9.5, curl, jq, tar, unzip and sha256sum. The first run needs outbound access for tools, providers and images. Rune uses OpenTofu 1.13.11 or downloads the checksum-verified Linux amd64 executable to .tools/. No separate kind binary is needed.

## Run from this folder

```sh
rune check
rune plan
rune run
```

For a local render with no provider downloads, use `rune offline` with Flux CLI, kubectl and local Kustomize resources. It skips provider validation.

OpenTofu manages `kind_cluster.lab` in bootstrap/main.tf. The default is a single node. For one control plane and two workers set `TF_VAR_workers=2` before the first plan and keep it set for this lab. Review any replacement plan separately.

`rune run` sequences cluster, bootstrap, sync and verify. The lab uses only `.state/kubeconfig` with context `kind-np-__LAB__`. Keep state and credentials local. Expect both Flux stages to report the same revision and the HTTP test to return “Welcome to nginx!”.

## Change and recover

- Default Gitless mode packages only releases/ and pushes through a short-lived loopback port to the in-cluster registry. Use only non-sensitive manifests. Run `rune sync` after changing or reverting them, then `rune verify`.
- For Git mode, put a trusted, credential-free HTTPS repository URL in bootstrap/git.url before provisioning. Its main branch must contain labs/__LAB__/releases/{crds,apps}. Flux reads the remote commit. Local edits require a separate publication step.
- For diagnostics, run `rune status`. Check node readiness, controller events and image pulls. A kube-proxy fsnotify error can indicate a host inotify limit. Use a single-node lab on constrained hosts.
- `rune destroy` prompts before removing the dedicated cluster and its data. Retain the local OpenTofu state until teardown succeeds.
