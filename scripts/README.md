# kubeplugin

`kubeplugin` reports current pod CPU and memory usage in one namespace. It uses the current kubectl context or the kubeconfig selected through `KUBECONFIG`. It reads metrics without modifying Kubernetes resources.

## Usage

Run the script directly:

```bash
bash scripts/kubeplugin kube-system
bash scripts/kubeplugin --help
```

To install it as a kubectl plugin, save an executable copy named `kubectl-kubeplugin` in a directory on your `PATH`:

```bash
mkdir -p "$HOME/.local/bin"
install -m 755 scripts/kubeplugin "$HOME/.local/bin/kubectl-kubeplugin"
export PATH="$HOME/.local/bin:$PATH"
kubectl plugin list
kubectl kubeplugin kube-system
```

The `export` applies to the current shell. The source file stays at `scripts/kubeplugin`, as required by the assignment; the installed filename supplies kubectl's required `kubectl-` prefix. Krew installation is not required. [Plugin discovery](https://kubernetes.io/docs/tasks/extend-kubectl/kubectl-plugins/)

The output is comma-separated text with this header:

```text
Resource, Namespace, Name, CPU, Memory
```

Each row contains `pod`, the requested namespace, the pod name, CPU usage, and memory usage. Units are preserved from kubectl: for example, `10m` means 10 millicores and `64Mi` means 64 mebibytes. An empty successful response produces only the header. This is a metrics snapshot, not container logs or a historical performance report.

## Requirements and errors

Use Bash and kubectl with access to the intended cluster and its Metrics API, normally provided by Metrics Server. Authorization must permit reading pod metrics in the selected namespace. Fresh pods or a newly started Metrics Server may need time before measurements appear. [kubectl top pod](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_top/kubectl_top_pod/)

Missing, extra or invalid namespace arguments produce a usage error and exit status 2. Missing kubectl produces exit status 127. Kubernetes errors remain on stderr and retain kubectl's nonzero exit status; a failed request does not emit a success-looking report header.

The original script used `$0`, which is the script filename, as a resource type. It also passed an empty namespace to `-n` when invoked without arguments. The replacement validates one namespace, explicitly requests pod metrics, quotes arguments, and uses Bash `read` and `printf` instead of per-row `echo`/`awk` processes or header removal with `tail`.

## Verification

Live test passed on 2026-12-06 at 18:28:18 UTC in Codespace `asciiartify-argocd-poc-9746jp779v6f449`, using context `k3d-asciiartify-argocd`. `kubectl plugin list` discovered the executable, `kubectl kubeplugin --help` succeeded, and `kubectl kubeplugin kube-system` returned the [real statistics snapshot](kube-system-stats.txt). Measurements change over time; this file records the readings available during that invocation.

The saved [test procedure](../.docs/scripts/2026-12-06-test-kubeplugin.sh) resumes the existing Codespace, waits for the Kubernetes and Metrics APIs, installs the plugin into a workspace-local test directory, invokes it through kubectl, and saves the actual output. Local mocked checks also passed for invalid arguments, help, output formatting, upstream error propagation, empty results and missing kubectl.
