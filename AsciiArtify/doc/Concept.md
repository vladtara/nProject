# AsciiArtify: local Kubernetes environment

Date: 2026-12-06

Status: documentation reviewed; practical tests and recording await approval of the saved lab script.

This concept is stored in `AsciiArtify/` inside the existing `vladtara/nProject` repository, as requested. It does not create a separate GitHub repository.

## Introduction

AsciiArtify is a two-developer startup planning an image-to-ASCII-art application that uses machine learning. Its immediate need is a local Kubernetes environment where developers can deploy an application, inspect failures, and repeat the same setup from version-controlled files.

The candidates solve that problem in different ways:

- **minikube** creates local Kubernetes clusters using container or virtual-machine drivers. It emphasizes interactive development and learning. [Getting started](https://minikube.sigs.k8s.io/docs/start/)
- **kind** creates Kubernetes nodes as containers and supports disposable clusters defined in configuration files. It fits repeatable integration tests and Kubernetes compatibility checks. [Quick start](https://kind.sigs.k8s.io/docs/user/quick-start/)
- **k3d** runs the lightweight **K3s** distribution in containers. It supports server and agent nodes and integrates local service exposure. The assignment's reference to RKE is incorrect: k3d uses K3s. [Overview](https://k3d.io/stable/)

The proposed choice is **k3d for the initial application PoC**, with **kind as the alternative when upstream Kubernetes behavior or Podman is the main requirement**. This recommendation remains provisional until the practical checks below are completed.

## Comparison

The architecture row describes downloadable CLI assets in the pinned releases. CLI availability, container-image architecture, and the operating system inside a Kubernetes node are separate concerns. macOS and Windows require a Linux VM or equivalent environment to run these Linux nodes.

| Criterion | minikube | kind | k3d |
|---|---|---|---|
| Distribution | Kubernetes with a selectable driver | Kubernetes nodes bootstrapped with kubeadm | K3s, with bundled components and distribution-specific defaults |
| Release selected for this lab | v1.39.0 | v0.33.0 | v5.9.0 |
| Desktop operating systems | Linux, macOS, Windows | Linux, macOS, Windows | Linux, macOS, Windows |
| CLI release architectures | Linux: AMD64, ARM64, PPC64LE, S390X; macOS: AMD64, ARM64; Windows: AMD64 | Linux/macOS: AMD64, ARM64; Windows: AMD64 | Linux: AMD64, ARM64, ARM, 386; macOS: AMD64, ARM64; Windows: AMD64 |
| Runtime choices | Multiple container and VM drivers | Docker, Podman, or nerdctl providers | Docker API; Podman compatibility is experimental |
| Multiple nodes | Supported with `--nodes`; not limited to one node | Multiple control-plane and worker nodes in a YAML configuration | Multiple servers and agents; optional load-balancer container |
| Automation | CLI flags, profiles, add-ons, image loading | CLI, versioned YAML, pinned node images, log export | CLI, configuration files, image import, registry and cluster lifecycle commands |
| Networking and storage | Add-ons, service helpers, tunnel support; storage behavior depends on driver and provisioner | Explicit configuration; LoadBalancer support can be added through Cloud Provider KIND | K3s provides Traefik, ServiceLB, CoreDNS and local-path storage; host ports must still be mapped |
| Management and monitoring | `kubectl`, status commands, add-ons such as Headlamp | `kubectl`, exported logs, separately installed monitoring components | `kubectl`, k3d lifecycle commands, K3s components; add long-term monitoring separately |
| Learning effort for this team | Helpful development commands, but driver choices add concepts | Small CLI; networking and add-ons require more explicit setup | Fewer components to assemble for a basic HTTP application |
| Expected deployment cost | Depends strongly on driver, enabled add-ons and image cache | Disposable containers suit repeated test runs; node-image downloads can dominate first startup | K3s is designed for a smaller installation; actual startup and memory use must be measured |
| Main compatibility risk | Driver, storage and host-platform differences | Containerized nodes do not reproduce a managed cloud cluster | K3s defaults may differ from the eventual production distribution |

Sources for platform assets: [minikube v1.39.0](https://github.com/kubernetes/minikube/releases/tag/v1.39.0), [kind v0.33.0](https://github.com/kubernetes-sigs/kind/releases/tag/v0.33.0), [k3d v5.9.0](https://github.com/k3d-io/k3d/releases/tag/v5.9.0). The exact release assets were checked, rather than assuming identical Windows ARM support across all tools.

Sources for topology and integration: [minikube multiple nodes](https://minikube.sigs.k8s.io/docs/tutorials/multi_node/), [minikube add-ons](https://minikube.sigs.k8s.io/docs/handbook/addons/), [kind configuration](https://kind.sigs.k8s.io/docs/user/configuration/), [Cloud Provider KIND](https://kind.sigs.k8s.io/docs/user/loadbalancer/), [K3s components](https://docs.k3s.io/), [K3s features in k3d](https://k3d.io/stable/usage/k3s/).

All three can simulate multiple nodes on one computer. That supports scheduling and application-recovery exercises, but provides neither independent host failure domains nor evidence of production scaling. Minikube's default host-path provisioner also has a documented multi-node limitation; a suitable alternative provisioner is needed for that scenario.

## Advantages and disadvantages

### minikube

Useful when the developers want guided exploration, driver flexibility, and convenient add-ons. Its documented multi-node support addresses the concern that it can only create one node. The tradeoff is a larger set of driver-dependent behaviors to understand. Storage and networking should be checked on the chosen driver rather than assumed to match another developer's setup.

### kind

Useful when clusters must be recreated from configuration and the team wants to exercise upstream Kubernetes behavior. Its project documentation includes configuration, image loading, rootless operation and log export. The tradeoff for beginners is assembling service exposure and monitoring deliberately. It is a good candidate for later GitHub Actions integration, but an ephemeral local cluster does not establish production reliability.

### k3d

Useful when the first milestone is making an application reachable with few setup steps. K3s bundles components that would otherwise need separate installation, while k3d manages containerized nodes and port mappings. Its tradeoffs are K3s-specific defaults, experimental Podman support, and local networking/storage differences from production. K3d is community-driven, not an official Rancher/SUSE product with an implied support contract. [Project status](https://k3d.io/stable/)

No stability ranking or numeric speed advantage is claimed from documentation alone. The practical checks assess whether each pinned setup works on this machine; they do not measure community size or long-term reliability.

## Docker licensing and Podman

Docker Desktop and Docker Engine must be evaluated separately. Docker's current terms allow free Desktop use by small businesses with **fewer than 250 employees AND less than USD 10 million annual revenue**, as well as listed personal, educational and non-commercial uses. Larger commercial organizations and government entities require a paid subscription. Two developers satisfy the employee criterion, but the company's revenue and applicable usage terms still need checking. Docker states that the open-source licensing of Docker Engine and Moby is unchanged. [Docker Desktop terms](https://docs.docker.com/subscription-billing/desktop-license/)

Docker Hub pull limits are another issue, separate from Desktop licensing. Shared IP addresses and repeated cold CI runs can exhaust an applicable pull allowance. Cache images, authenticate where appropriate, and consider a registry such as GHCR or Quay for application images. Changing the registry does not change Desktop licensing. The Hello World image in this lab comes from `registry.k8s.io`; the cluster tools can still pull infrastructure images from Docker Hub. [Docker Hub limits](https://docs.docker.com/docker-hub/usage/)

Podman is an open-source alternative under Apache-2.0. On macOS and Windows, its Linux containers also run through a Podman machine; replacing Docker does not remove that virtualization requirement. [Podman license](https://github.com/containers/podman/blob/main/LICENSE), [installation and platform model](https://podman.io/docs/installation)

| Tool with Podman | Documented status | Practical implication |
|---|---|---|
| minikube | Experimental Podman driver | Validate rootless prerequisites, UID/GID mappings and the chosen container runtime before standardizing it |
| kind | Documented rootless Podman provider | The strongest documented starting point here for a Podman-first trial; check cgroup v2, delegation and network prerequisites |
| k3d | Experimental compatibility through Podman's Docker API | Requires socket configuration and networking validation; do not assume a drop-in replacement |

Sources: [minikube Podman driver](https://minikube.sigs.k8s.io/docs/drivers/podman/), [kind rootless requirements](https://kind.sigs.k8s.io/docs/user/rootless/), [k3d Podman integration](https://k3d.io/stable/usage/advanced/podman/).

For this PoC, use Docker Engine on Linux where available. If the team uses Desktop, review eligibility before adopting it. If avoiding Desktop is a firm requirement, trial kind with Podman on the developers' actual machines before selecting that combination. Podman has not been installed or practically tested in this lab.

## Practical evaluation

The prepared procedure creates two-node clusters sequentially, deploys the same manifest, checks the HTTP response, scales the application to two replicas, and removes each temporary cluster. The k3d exercise additionally checks Traefik ingress and replacement of a deleted pod.

The test host is Linux AMD64 with approximately 11 GiB RAM and Docker Engine 29.8.2. The tools run through a temporary helper container that uses the host Docker socket and network. Downloaded binaries and kubeconfigs are kept in ignored project directories. This is a functional comparison on one host, not a controlled timing or memory benchmark.

| Tool | Selected Kubernetes version | Node readiness | Hello World and scaling | Current result |
|---|---|---|---|---|
| minikube v1.39.0 | v1.36.0 | Pending | Pending | Not executed |
| kind v0.33.0 | v1.36.4 | Pending | Pending | Not executed |
| k3d v5.9.0 | K3s v1.36.0-k3s1 | Pending | Pending | Not executed |

Different patch versions and distributions prevent treating startup observations as an equal-performance benchmark. macOS, Windows, ARM hosts, Podman, GPU workloads, persistent-volume recovery and production load are outside the executed scope unless separately recorded as tested.

The [saved lab script](../../.docs/scripts/2026-12-06-asciiartify-lab.sh) contains the exact download URLs, checksums, cluster commands and cleanup operations. Its syntax has been checked; execution requires approval under this repository's machine-change rules.

## Demonstration

Recording status: pending practical execution. No demo or successful result is claimed yet.

The recording will show cluster creation, two ready nodes, deployment, an HTTP response, scaling, ingress, pod replacement and cleanup. The resulting GIF will be embedded here, alongside the original asciinema recording for full-speed playback. [Asciinema recording](https://docs.asciinema.org/manual/cli/quick-start/), [GIF conversion](https://docs.asciinema.org/manual/agg/usage/)

The application is a Kubernetes test HTTP server, not an implementation of the ML product. It returns the supplied greeting through its `/echo` endpoint. [Endpoint definition](https://github.com/kubernetes/kubernetes/blob/master/test/images/agnhost/netexec/netexec.go)

### Repeat the k3d exercise

With Docker, k3d and kubectl installed, start at the repository root. Review the commands before running them; they create and later delete the named demonstration cluster.

```bash
cd AsciiArtify
mkdir -p .state
export KUBECONFIG="$PWD/.state/manual-k3d.kubeconfig"

k3d cluster create asciiartify-manual \
  --servers 1 --agents 1 \
  --image rancher/k3s:v1.36.0-k3s1 \
  --api-port 127.0.0.1:6550 \
  --port '127.0.0.1:8088:80@loadbalancer' \
  --kubeconfig-update-default=false \
  --kubeconfig-switch-context=false \
  --wait

k3d kubeconfig get asciiartify-manual > "$KUBECONFIG"
kubectl wait --for=condition=Ready nodes --all --timeout=180s
kubectl get nodes
kubectl apply -f demo/hello.yaml
kubectl -n asciiartify rollout status deployment/hello --timeout=180s
kubectl apply -f demo/ingress.yaml
```

Once Traefik has processed the ingress, request the greeting:

```bash
curl --fail 'http://127.0.0.1:8088/echo?msg=Hello%20World%20from%20AsciiArtify'
```

Expected response: `Hello World from AsciiArtify`. If ingress is still starting, inspect `kubectl -n kube-system get pods` and retry after it is ready.

Scale and inspect the application:

```bash
kubectl -n asciiartify scale deployment/hello --replicas=2
kubectl -n asciiartify rollout status deployment/hello --timeout=180s
kubectl -n asciiartify get pods,service -o wide
```

Remove only this demonstration cluster when finished:

```bash
k3d cluster delete asciiartify-manual
```

Manifests: [Hello World deployment and service](../demo/hello.yaml), [Traefik ingress](../demo/ingress.yaml), [kind two-node configuration](../demo/kind.yaml). Service exposure follows the [k3d ingress guide](https://k3d.io/stable/usage/exposing_services/).

## Conclusion

Recommend k3d for the first application PoC if the practical checks pass. Its bundled ingress and storage components reduce the number of initial decisions for a team without DevOps experience. Keep manifests and pinned tool versions in GitHub so both developers can reproduce the setup.

Use kind when upstream Kubernetes compatibility, disposable integration environments or a documented Podman workflow is the priority. Use minikube when learning Kubernetes, driver flexibility and interactive add-ons matter more than minimizing configuration choices.

Before adopting the environment beyond this PoC, test the actual inference service's CPU/GPU requirements, image architectures, model memory and persistence needs. A successful Hello World deployment proves the local deployment workflow, not ML performance or production scalability.
