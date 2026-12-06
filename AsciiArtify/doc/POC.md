# AsciiArtify: Argo CD proof of concept

Status: deployed and verified on 2026-12-06 in Codespace `asciiartify-argocd-poc-9746jp779v6f449`. Both nodes are Ready; Argo CD UI, QA login, anonymous API rejection, Git synchronization and Hello World HTTP checks passed. The port is private, so shared team access has not been tested.

Owner UI: [Argo CD](https://asciiartify-argocd-poc-9746jp779v6f449-8080.app.github.dev). The Codespace must be running. [Execution receipt](evidence/argocd-result.txt), [access details](evidence/argocd-access.txt).

The answer is saved in `AsciiArtify/` in [vladtara/nProject](https://github.com/vladtara/nProject), as requested. The target branch is `main`.

## Purpose

Deploy Argo CD on the k3d environment selected in [Concept.md](Concept.md), provide browser access, and check that it can deploy an application from Git. The sample is the existing Hello World HTTP service, not the future ML product.

The launcher creates a new Linux AMD64 Codespace with 2 CPUs and 8 GiB RAM. It copies the local PoC inputs into that instance, creates one K3s server and one agent, and installs the standard Argo CD distribution with its API and UI. This is a temporary development environment, not a highly available service.

Pinned versions: k3d `v5.9.0`, K3s `v1.36.0-k3s1`, kubectl `v1.36.0`, Argo CD `v3.6.4`, asciinema `2.4.0`, and agg `1.9.0`. Downloads of the standalone binaries and Argo CD installation manifest are checked against SHA-256 values in the script. Kubernetes 1.36 is included in Argo CD 3.6's [tested versions](https://github.com/argoproj/argo-cd/blob/v3.6.4/docs/operator-manual/tested-kubernetes-versions.md).

## Files

- [Codespace launcher](../../.docs/scripts/2026-12-06-argocd-codespace.sh): create or resume this PoC instance, copy inputs, deploy, record, and download evidence.
- [Remote setup and verification](../../.docs/scripts/2026-12-06-argocd-remote.sh): install tools, create the cluster, configure Argo CD, and test the deployment.
- [Access configuration](../poc/access.yaml): authenticated QA account and read access to the sample application.
- [Argo CD Application](../poc/application.yaml): track `main` in this repository and synchronize `AsciiArtify/demo/hello.yaml`.

The Application includes only `hello.yaml`; the neighboring kind configuration and ingress file are not part of this GitOps deployment. [Directory filtering](https://argo-cd.readthedocs.io/en/stable/user-guide/directory/)

## Run from the local repository

Prerequisites: Bash, Git, GitHub CLI, Python 3, curl and tar. GitHub CLI must be authenticated as `vladtara` with repository and Codespaces access. The account must have available Codespaces capacity. The launcher uses the repository's default Codespaces environment, which must provide Docker and Python's venv module; it checks Docker before creating a cluster.

Review both scripts before running. From the repository root, choose one mode.

Owner-only access:

```bash
bash .docs/scripts/2026-12-06-argocd-codespace.sh private
```

Shared team access through an Argo CD login page:

```bash
bash .docs/scripts/2026-12-06-argocd-codespace.sh public
```

The public mode exposes the login page to the internet after the local authentication and deployment checks pass. Argo CD still requires credentials. The private mode is visible only to the Codespace owner and therefore does not provide a shared team URL. Organization-only visibility is unavailable for this personal repository. [Codespaces port visibility](https://docs.github.com/en/codespaces/developing-in-a-codespace/forwarding-ports-in-your-codespace#sharing-a-port)

The instance name is saved in `AsciiArtify/.state/argocd/codespace-name`. Rerunning the launcher resumes that instance. It does not create another instance while the receipt exists. If creation is interrupted before the name is saved, the script reports an existing matching instance instead of creating a duplicate.

The Codespace has a 30-minute idle timeout and a seven-day retention period. The launcher leaves the cluster running. Stopping the Codespace makes the UI unavailable; restarting and rerunning the launcher restores the forwarding process. Codespaces usage is charged against the account's available allowance or billing arrangement.

## Open the Argo CD interface

1. After a successful run, open the HTTPS UI address printed by the launcher. It has the form `https://<codespace-name>-8080.app.github.dev`.
2. Open the new Codespace from [your Codespaces list](https://github.com/codespaces).
3. In its terminal, retrieve the QA password outside any recording:

   ```bash
   cat /workspaces/nProject/AsciiArtify/.state/argocd/qa-password
   ```

4. Log in as `qa`. Open **Applications**, then **asciiartify-hello**.
5. Check **Synced**, **Healthy**, the Git revision, and the Deployment, Service and Pod resources.

For shared access, distribute the URL and QA password through the team's private channel. This PoC account can inspect the sample application; it cannot change or sync it. Replace the shared demonstration account with individual identities or SSO before regular team use.

The owner can obtain the bootstrap administrator password in the Codespace terminal when administrative access is needed:

```bash
cd /workspaces/nProject
export KUBECONFIG="$PWD/AsciiArtify/.state/argocd/kubeconfig"
AsciiArtify/.tools/kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 --decode
printf '\n'
```

Use username `admin` with that password. Do not include either password in the recording or Git. The initial secret contains the bootstrap password, so it no longer represents the login password after an administrator changes it. [Initial login](https://argo-cd.readthedocs.io/en/stable/getting_started/), [local accounts](https://argo-cd.readthedocs.io/en/stable/operator-manual/user-management/)

Browser HTTPS terminates at the Codespaces proxy. Port 8080 forwards HTTP to the Argo CD service inside this development instance, using `server.insecure=true`. Anonymous Argo CD access is disabled. This setup relies on Codespaces for external TLS and is not a standalone production ingress configuration. [Server parameters](https://argo-cd.readthedocs.io/en/stable/operator-manual/argocd-cmd-params-cm-yaml/)

## Verification and demo

The recording shows the actual output of these checks:

| Check | Required result | Recorded result |
|---|---|---|
| Kubernetes nodes | Both nodes Ready | Passed |
| Argo CD components | Deployments and application controller rolled out | Passed |
| UI endpoint | Argo CD HTML returned | Passed through port-forward |
| Anonymous application API | HTTP 401 or 403 | Passed |
| QA authentication | Login and sample application read succeed | Passed |
| GitOps deployment | Application Synced and Healthy, Git revision shown | Passed at `c40848688357d62fcebdc77f03883c852d542a92` |
| Application HTTP | `Hello World from AsciiArtify` | Passed |
| Shared HTTPS URL, public mode only | Argo CD login page returned externally | Not tested; private visibility selected |

The setup uses the official installation manifest with server-side apply, waits for the workloads, and then applies the Application. Argo CD performs the sample deployment from Git. The script does not deploy the sample directly with `kubectl`. [Installation procedure](https://argo-cd.readthedocs.io/en/stable/getting_started/)

After successful execution, the launcher copies the asciinema recording, GIF and verification receipt into `AsciiArtify/doc/evidence/`. It also writes the instance name, URL and visibility into `argocd-access.txt`. It does not copy passwords, kubeconfigs or tool caches. No upload to asciinema.org is required.

![Argo CD readiness, login and GitOps checks](evidence/argocd-demo.gif)

[Original asciinema recording](evidence/argocd-demo.cast). This records the live verification after installation, not the installation download progress.

To repeat the checks and recording inside the same Codespace:

```bash
cd /workspaces/nProject
bash .docs/scripts/2026-12-06-argocd-remote.sh record
```

## Troubleshooting

If Codespace creation fails, inspect the GitHub CLI error and account quota. Do not remove the saved instance receipt to retry: it prevents duplicate instances.

The executed scripts include fixes found during this run: fixed remote paths use `gh codespace cp -e` for the installed CLI's quoting issue; the bcrypt parser accepts the CLI's `Password:` prompt; the launcher registers port 8080 explicitly without an editor and passes the instance name into SSH commands. [GitHub CLI quoting issue](https://github.com/cli/cli/issues/6148)

If deployment fails, inspect the dedicated cluster from the Codespace terminal:

```bash
cd /workspaces/nProject
export KUBECONFIG="$PWD/AsciiArtify/.state/argocd/kubeconfig"
AsciiArtify/.tools/kubectl get nodes
AsciiArtify/.tools/kubectl -n argocd get pods
AsciiArtify/.tools/kubectl -n argocd get events --sort-by=.lastTimestamp
AsciiArtify/.tools/kubectl -n argocd get application asciiartify-hello -o yaml
cat AsciiArtify/.state/argocd/forward.log
```

An unavailable browser URL can mean the Codespace stopped, forwarding exited, or private visibility blocked a teammate. Rerun the launcher to restore forwarding and inspect port 8080 in the Codespace's **Ports** tab. The backend protocol should be HTTP; the external browser URL remains HTTPS.

## PoC conclusion

The executed checks demonstrate a working k3d cluster, authenticated Argo CD UI and Git-driven sample deployment in a new Codespace. This provides the environment for the MVP workflow. Public or organization-wide team access, production availability and ML performance were not tested.
