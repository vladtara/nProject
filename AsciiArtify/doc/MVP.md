# AsciiArtify MVP: application and automatic synchronization

Status: deployed, tested and recorded on 2026-12-06 in Codespace `asciiartify-argocd-poc-9746jp779v6f449`. Image conversion passed. Argo CD automatically deployed commit `1706cd89b7b95da45a897bf6a7fd8aebd2c85bad`, changing the deployment from one ready replica to two. Both MP4 videos, GIF previews and original asciinema recordings are saved below.

This document stays in `AsciiArtify/` within `vladtara/nProject`, as requested. The course asks for `https://github.com/<username>/AsciiArtify` with `doc/Concept.md`, `doc/POC.md` and `doc/MVP.md` on `main`. This repository's current name and nested paths do not match that submission format. Resolve that before submitting; no separate documentation repository is created here.

## Deployment

The product source is [den-vasyliev/go-demo-app](https://github.com/den-vasyliev/go-demo-app). The created fork is [vladtara/go-demo-app](https://github.com/vladtara/go-demo-app), with `deploy/asciiartify/workload.yaml` on `main`. Argo CD watches that directory in the fork.

The minimal deployment runs the upstream image-conversion HTTP service with a ClusterIP Service. Its `POST /img` endpoint accepts a multipart field named `image` and returns ASCII output. The prepared demo uploads a PNG and its inverted version, checks for distinct multiline ASCII responses, and displays one result. This demonstrates image conversion; it does not establish that an ML inference model runs. [Image handler](https://github.com/den-vasyliev/go-demo-app/blob/599e1af/src/imgHandler.go), [routing and options](https://github.com/den-vasyliev/go-demo-app/blob/599e1af/src/main.go)

The manifest uses the upstream chart's `denvasyliev/k8sdiy:build-599e1af` image, pinned to digest `sha256:c8ddb1c6987a473477b22c46a15185667682526b097036822521b6ba755809fb`. This Linux AMD64 image passed the live upload tests and reported version `k8sdiy-img:599e1af`. The full upstream Helm installation includes additional services that are not needed for this direct image-conversion endpoint. [Upstream image selection](https://github.com/den-vasyliev/go-demo-app/blob/41810beb32195656fe00a2fdf80e90be98361656/helm/values.yaml)

This is a configuration delivery demonstration using an existing image. It does not add a CI image-build pipeline or claim that the container was built from the fork's latest commit. The image is hosted on Docker Hub; pull availability and limits must be checked during deployment.

## Files

- [Argo CD Application](../mvp/application.yaml): fork URL, `main`, `deploy/asciiartify`, automatic sync, pruning and self-healing.
- [Deployment and Service](../mvp/workload.yaml): the baseline copied into the fork, initially one replica.
- [Sample image](../mvp/sample.png) and [inverted image](../mvp/sample-inverted.png): deterministic input fixtures for the product check.
- [Local orchestration script](../../.docs/scripts/2026-12-06-asciiartify-mvp.sh): fork preparation, Git commits, deployment and recordings.
- [Codespace script](../../.docs/scripts/2026-12-06-asciiartify-mvp-remote.sh): cluster checks, application setup and conversion tests.

The local workload file is a bootstrap template. After preparation, the watched configuration lives in the fork. Editing this template in `nProject` alone does not update the running application.

## Prerequisites

The [PoC deployment and checks](POC.md) were completed before the MVP test. The full three-tool comparison in [Concept.md](Concept.md) is still pending. To repeat the MVP procedure, the PoC Codespace must be running, with its instance receipt in `AsciiArtify/.state/argocd/codespace-name`. The remote script checks the kubeconfig context and cluster UID before doing anything to Kubernetes.

Run the local commands below from the `nProject` repository root on Linux AMD64 in a live terminal. They require Git, GitHub CLI, Python 3, Bash, tar, `uv` for recording, and FFmpeg for MP4 export. GitHub CLI must be authenticated as `vladtara` with repository and Codespaces permissions; Git author name and email must be configured. The PoC supplies the remote tools and checksum-pinned GIF renderer.

Execution changes GitHub and Kubernetes state. The test run was authorized by the request to test the MVP and record it. It created commits in the product fork. Documentation and video publication in `nProject` are separate from those demonstration commits.

## 1. Prepare the fork

```bash
bash .docs/scripts/2026-12-06-asciiartify-mvp.sh prepare
```

This creates the fork if absent, verifies its upstream parent, clones it into ignored `AsciiArtify/.state/mvp/go-demo-app`, adds the baseline manifest, commits it and pushes `main` to the fork. It does not push to the upstream repository or change the current repository's remotes.

Reruns accept the baseline or the two-replica demo result. They do not reset the demo to one replica or overwrite a different deployment. An unclean checkout, divergent Git history, or an unrelated fork causes a failure for review.

## 2. Create the Argo CD application

```bash
bash .docs/scripts/2026-12-06-asciiartify-mvp.sh deploy
```

The script copies only the MVP inputs to the existing PoC Codespace. It creates `asciiartify-mvp` in Argo CD, adds read access for the existing `qa` account, and waits for the fork's exact Git revision, successful synchronization, healthy application and expected ready replica count.

Open the Argo CD URL from the PoC and log in with the same QA credentials. Select **asciiartify-mvp** and inspect the repository, revision, **Synced**, **Healthy**, Deployment, Service and Pod. The PoC's private/public port choice still controls who can reach that UI. Rerunning the PoC setup can restore its original QA policy; rerun this MVP deploy step afterward to restore MVP read access.

Only the Argo CD Application and access policy are applied directly. Argo CD creates the application workloads from Git. Pruning can remove managed resources deleted from Git; `allowEmpty: false` prevents an automatic sync from pruning the entire application to an empty resource set. [Automatic sync behavior](https://argo-cd.readthedocs.io/en/stable/user-guide/auto_sync/)

## 3. Record product functionality

```bash
bash .docs/scripts/2026-12-06-asciiartify-mvp.sh record-product
```

The recording shows the ready deployment, application version, image upload and resulting ASCII art. A second upload using the inverted PNG must produce a different result. The script checks both HTTP requests, multiline printable output and the absence of an HTML error page. These checks are functional evidence, not a pixel-accurate quality assessment.

The product's temporary port-forward binds to Codespace loopback and exits after testing. No additional public port is opened. The recording uses the real product API through SSH; the application does not need a custom web UI for this demo.

Input fixture:

![Letter A used for the image conversion test](../mvp/sample.png)

![Image upload and ASCII response](evidence/mvp-product.gif)

[Watch the product MP4](evidence/mvp-product.mp4), [original terminal recording](evidence/mvp-product.cast), [execution receipt](evidence/mvp-product-result.txt).

Both uploads succeeded and produced distinct multiline ASCII output. The MP4 is 16.1 seconds and its final frame was checked for readable output.

## 4. Record automatic synchronization

```bash
bash .docs/scripts/2026-12-06-asciiartify-mvp.sh record-sync
```

This recording must show the complete transition:

1. The starting Git revision is synchronized and its replica count is ready.
2. The script changes only the replica count between one and two in the fork's manifest and displays the Git diff.
3. It commits and pushes the change to the fork's `main` branch.
4. Argo CD detects the new revision through polling and synchronizes it automatically.
5. The script checks that both the reported sync revision and successful operation revision match the pushed commit, then verifies the requested updated, ready and available replica count.

No manual Sync action, refresh request, `argocd app sync`, or `kubectl scale` is used. Polling can take several minutes; the script waits up to 15 minutes for synchronization. Keep the Argo CD application view open to observe the revision and resource tree changing. [Polling and sync semantics](https://argo-cd.readthedocs.io/en/stable/user-guide/auto_sync/)

The script preserves a completed recording on rerun. If a recording fails after its push, the failed attempt stays under `.state/mvp/`. A retry checks the current synchronized state and records a new Git change to the other replica count. It does not reset Kubernetes directly or present an old deployment as a new transition.

![Git push followed by automatic synchronization](evidence/mvp-sync.gif)

[Watch the auto-sync MP4](evidence/mvp-sync.mp4), [original terminal recording](evidence/mvp-sync.cast), [execution receipt](evidence/mvp-sync-result.txt).

The reviewed 83.5-second video shows commit [1706cd8](https://github.com/vladtara/go-demo-app/commit/1706cd89b7b95da45a897bf6a7fd8aebd2c85bad), a Git diff changing one replica to two, the push, polling at the previous revision, and the new revision becoming Synced and Healthy with two ready pods. The starting revision was `d89ae550d4c5f04cea935718710e1d20c0e21d03`.

Two earlier recording attempts were not published: one was terminated after its push, and another hit a shell read error after its checks passed. Those attempts produced real replica changes in the fork. The published recording is a complete later transition, recorded from an unchanged script copy and accepted only after a successful command exit.

Recordings are made locally from actual commands, including the remote output. The recorder runs an unchanged copy of the launcher and checks command success independently of asciinema's exit code. Final files are published only after GIF and MP4 conversion succeed. GIF and MP4 playback cap idle gaps at two seconds; the original casts retain the recorded timing. Playback duration is not a synchronization benchmark. No upload to asciinema.org is required, and GitHub credentials are not copied into the Codespace.

## Acceptance evidence

| Required evidence | Current status |
|---|---|
| Concept practical comparison and demo | Pending execution |
| PoC cluster, Argo CD and UI access | Passed with private owner-only UI access |
| Product fork and watched `main` configuration | Created and synchronized |
| Image conversion functionality demo | Passed; GIF, MP4 and cast saved |
| Git push and automatic synchronization demo | Passed at `1706cd89b7b95da45a897bf6a7fd8aebd2c85bad`; two ready replicas |
| Both recordings embedded and playable in Markdown | GIFs embedded, MP4s linked; both final video frames inspected |
| Submission repository name, root paths and `main` branch | Current nested layout differs from the required format |

The MVP deployment and both demos are verified. The reviewed recordings and documents are included in this repository. Before submission, complete the outstanding Concept comparison and resolve the repository layout requirement on the submission repository's `main` branch.

## Troubleshooting

For `ImagePullBackOff`, inspect pod events and registry access. For `OutOfSync` or `Degraded`, inspect the Application conditions and operation result before changing anything. From the Codespace terminal:

```bash
cd /workspaces/nProject
export KUBECONFIG="$PWD/AsciiArtify/.state/argocd/kubeconfig"
AsciiArtify/.tools/kubectl -n argocd get application asciiartify-mvp -o yaml
AsciiArtify/.tools/kubectl -n asciiartify-mvp get pods
AsciiArtify/.tools/kubectl -n asciiartify-mvp get events --sort-by=.lastTimestamp
AsciiArtify/.tools/kubectl -n asciiartify-mvp logs deployment/go-demo-app --tail=50
```

If Git push fails, preserve the ignored clone and inspect its local commit and remote history before retrying. A non-fast-forward failure is not permission to force-push. If the conversion test fails, inspect the saved response and port-forward log in `AsciiArtify/.state/mvp/`; do not treat successful health probes as proof that image conversion works.
