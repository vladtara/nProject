# Archive · Monitoring lab in GitHub Codespaces

This document records the original Codespace setup as of 2026-12-06. For the completed local assignment see [README.md](README.md).
This assignment uses kind, OpenTofu, Argo CD, and Uptime Kuma in a dedicated Codespace. The test application will be [responcer](https://github.com/vladtara/responcer).

Current state: the base stack was deployed and verified on 2026-12-06 in `monitoring-kind-lab-g4wx7g4qj5whwx45`. The kind node is Ready, all five Helm releases are deployed, both persistent volumes are bound, and the registry passed a host-side push followed by a kind containerd pull. Both OpenTofu stages report no changes.

Private interfaces, available while the Codespace is running and you are signed in to GitHub:

- [Uptime Kuma](https://monitoring-kind-lab-g4wx7g4qj5whwx45-3001.app.github.dev)
- [Argo CD](https://monitoring-kind-lab-g4wx7g4qj5whwx45-8080.app.github.dev)
- [Codespace](https://github.com/codespaces/monitoring-kind-lab-g4wx7g4qj5whwx45)

Verification output: [base stack](evidence/base-stack.txt), [registry and OpenTofu checks](evidence/registry-and-validation.txt), and [private port registration](evidence/access.json). These are bootstrap checks, not the dashboard evidence required for submission. Kuma database/account setup, Keyword monitors, the application rollout, and its recording are still pending.

## Deployment order

1. Prepare the source files locally and review the saved scripts.
2. Create a separate Codespace with 4 CPUs and 16 GB RAM. Copy the prepared files and install pinned tools into `Monitoring/.tools/`.
3. Use tenv to install OpenTofu 1.13.11. Rune runs the saved automation scripts.
4. Use OpenTofu and `tehcyx/kind` 0.13.0 to create the kind cluster.
5. Use OpenTofu and `hashicorp/helm` 3.3.0 to deploy MetalLB, Argo CD, a persistent local registry, and Uptime Kuma. The local registry and Kuma use small charts in this folder.
6. Prepare and publish an application branch in `vladtara/responcer`, then let Argo CD deploy its Helm chart with automatic synchronization.
7. Record v1 Keyword monitoring, a weighted 25% v2 canary, a 100% v2 blue-green cutover, and v2 Keyword monitoring.
8. Save actual dashboard screenshots or video in the repository and submit the public raw artifact URL.

Steps 6 through 8 are the next implementation stage. The current `up` task deploys only the base stack. It does not create application deployments, monitors, or a completed assignment.

## Review and launch

The scripts create cloud resources and install tools. Review them before execution, as required by the supplied AGENTS.md:

- [Codespace launcher](../.docs/scripts/2026-12-06-monitoring-codespace.sh)
- [Tool installer](../.docs/scripts/2026-12-06-monitoring-tools.sh)
- [OpenTofu deployment and checks](../.docs/scripts/2026-12-06-monitoring-stack.sh)
- [Private access and evidence collection](../.docs/scripts/2026-12-06-monitoring-access.sh)
- [Registry integration test](../.docs/scripts/2026-12-06-monitoring-registry-test.sh)

Run these commands from the repository root **after approving the scripts**:

```bash
cd Monitoring
rune check
rune codespace
rune deploy
rune interfaces
```

`rune codespace` records the instance name and reuses it on retries. It copies source files without committing or pushing them. It installs tools only in the Codespace. Docker must already be running there; the script checks this and stops if it is unavailable.

Inside the Codespace:

```bash
cd /workspaces/nProject/Monitoring
export PATH="$PWD/.tools/bin:$PATH"
rune verify
rune access
rune validate
```

`rune interfaces`, run from the local checkout, registers private ports **3001** for Uptime Kuma and **8080** for Argo CD. You can also forward them in the Codespace Ports panel. Kuma initially redirects to `/setup-database`; database selection, account creation, and monitors are part of the next stage.

Argo CD uses its initial `admin` account. Retrieve its password in your own terminal, outside recordings:

```bash
KUBECONFIG="$PWD/.state/kubeconfig" kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 --decode
```

## Storage and networking

- OpenTofu has separate cluster and platform states. The Helm stage runs only after the intended kubeconfig and Kubernetes API are ready.
- The kind resource has `prevent_destroy`. The apply script also rejects plans containing deletions or replacements.
- The registry stores images on a PVC and is reachable from the Codespace at `localhost:5000`. kind mounts a containerd registry configuration that maps the same image names to the registry's NodePort.
- MetalLB gets a checked address range inside the actual Docker `kind` network. The application's LoadBalancer IP will be reachable inside the Codespace and cluster, not directly from the public Internet.
- Kuma stores its database and history on a PVC at `/app/data`. It survives pod restarts, but deleting the cluster or Codespace loses that local data. Capture and copy evidence before cleanup.
- The Codespace stops after 30 idle minutes and has seven-day retention after stopping. Stopped Codespaces still consume storage. Cleanup requires a separate explicit request.
- Tool downloads, kubeconfig, OpenTofu state, plans, and local receipts are ignored by Git. The verified provider lockfiles are saved alongside the two OpenTofu roots for the next commit.

## What the evidence must show

The app must return the exact text `Version: 1.0.0`, then `Version: 2.0.0`. Its existing `/api/v1/version` JSON response does not provide the requested literal text; a dedicated plain-text endpoint avoids changing that API contract.

Kuma must check that endpoint through the actual LoadBalancer IP. Record multiple v1 successes before switching, then multiple v2 successes after the final cutover. Keep both monitors on the same dashboard. The v1 Keyword monitor is expected to fail when only v2 is served; retain that history.

The 25% stage needs explicit HTTP routing weights and measured responses. Replica counts alone do not prove an exact request percentage. The final 100% stage switches the stable Service to the separate v2 deployment.

No Claude or GPT API is required. Uptime Kuma is one of the assignment's accepted alternatives. The eventual submission is a public raw link to a real dashboard screenshot or video, not this preparation document.

## References

- [Rune commands and Runefile syntax](https://github.com/rune-task-runner/rune)
- [tenv and OpenTofu version selection](https://github.com/tofuutils/tenv)
- [kind provider 0.13.0](https://registry.terraform.io/providers/tehcyx/kind/0.13.0)
- [Helm provider](https://registry.terraform.io/providers/hashicorp/helm/latest/docs)
- [kind local registry networking](https://kind.sigs.k8s.io/docs/user/local-registry/)
- [Uptime Kuma](https://github.com/louislam/uptime-kuma)
