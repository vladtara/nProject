# Kubernetes prompt engineering portfolio

Nine English prompts turn small deployment requirements into reviewable Kubernetes manifests. Each prompt asks for one resource and a specific check. The **EXAMPLE** links open the reviewed YAML, including a short audit comment.

[Prompt method](#prompt-method) · [Gateway API migration](#gateway-api-migration) · [kbot project](#kbot)

| NAME | PROMPT | DESCRIPTION | EXAMPLE |
| --- | --- | --- | --- |
| app.yaml | Generate a v1 Pod named app with labels app=demo and run=demo. Run gcr.io/k8s-k3s/demo:v1.0.0 in a container named app with one TCP port named http at 8000. In a YAML comment, check whether declaring a port makes the Pod publicly accessible. | A baseline Pod distinguishes container metadata from network exposure. | [Pod](yaml/app.yaml) |
| app-livenessProbe.yaml | Create a v1 Pod named app-liveness in namespace demo. Run gcr.io/k8s-k3s/demo:v1.0.0 as app. Name TCP port 8000 http and use that name for an HTTP liveness GET on /. Set initial delay 5s, timeout 1s, period 10s and failure threshold 3. In a YAML comment, check the port reference and explain the failure action. | A single named port fixes the 8000/8080 mismatch in the source example. | [Liveness](yaml/app-livenessProbe.yaml) |
| app-readinessProbe.yaml | Generate a v1 Pod app-readiness running gcr.io/k8s-k3s/demo:v2.0.0 as app on named port http at 8000. Probe / for liveness every 10s after 5s and /ready for readiness every 2s without delay. Use port http, 1s timeouts and three failures for both. Add a YAML comment explaining what happens if only readiness fails. | Separates traffic eligibility from container restarts. | [Readiness](yaml/app-readinessProbe.yaml) |
| app-volumeMounts.yaml | Write a v1 Pod app-volume running gcr.io/kuar-demo/kuard-amd64:1 as app on named port http at 8080. Probe /healthy for liveness and /ready for readiness. Mount a 64Mi emptyDir named data at /data. Add a YAML comment checking the volume name and data lifetime after Pod deletion. | Uses disposable storage for scratch files without exposing a node directory. | [Volume mount](yaml/app-volumeMounts.yaml) |
| app-cronjob.yaml | Create a batch/v1 CronJob app-cronjob that runs a busybox:1.37.0 container named hello every five minutes in UTC. Print Hello world, forbid overlapping Jobs and restart failed containers with OnFailure. Add a YAML comment interpreting the schedule and the overlap policy. | Updates the legacy CronJob API and handles slow scheduled runs. | [CronJob](yaml/app-cronjob.yaml) |
| app-job.yaml | Write a batch/v1 Job named app-job-rsync. Set backoffLimit to 0 and restartPolicy to Never. Mount PVC campaign-assets at /data/input. Use one sync container with image gcr.io/google.com/cloudsdktool/google-cloud-cli:596.0.0-stable and command ["gcloud", "storage", "rsync", "gs://example-campaign-assets/", "/data/input", "--recursive"]. Add one YAML comment about required access and retention of extra local files. | A one-off asset sync uses a claim and avoids destructive mirror deletion. | [Job](yaml/app-job.yaml) |
| app-multicontainer.yaml | Create a v1 Pod app-multi-containers sharing one emptyDir named html. A busybox:1.37.0 writer replaces /html/index.html with the UTC date every second. An nginx:1.29.3-alpine web container serves the same volume read-only at /usr/share/nginx/html on port 80. In a YAML comment, trace the shared file and identify which container can write. | A producer updates the landing page while the web server has read-only access. | [Two containers](yaml/app-multicontainer.yaml) |
| app-resources.yaml | Generate a v1 Pod app-resource running gcr.io/kuar-demo/kuard-amd64:1 as app on port http at 8080 with HTTP liveness /healthy and readiness /ready. Request 100m CPU and 128Mi memory. Limit CPU to 100m and memory to 256Mi. In a YAML comment, compare requests with limits and explain their scheduling effect. | Shows how a scheduler reservation differs from a runtime memory ceiling. | [Resource budget](yaml/app-resources.yaml) |
| app-secret-env.yaml | Write a v1 Pod app-secret-env with restartPolicy Never. Use redis:7.4-alpine as mycontainer. Populate SECRET_USERNAME and SECRET_PASSWORD from required keys username and password of existing Secret mysecret1 using valueFrom.secretKeyRef. Emit references only. In a YAML comment, check missing-key behavior and whether injection configures Redis authentication. | Keeps credentials out of YAML and identifies the dependency on a separate Secret. | [Secret references](yaml/app-secret-env.yaml) |

## Prompt method

I adapted the [course examples](https://github.com/den-vasyliev/go-demo-app/tree/master/yaml) using Lee Boonstra’s [Prompt Engineering](https://www.kaggle.com/whitepaper-prompt-engineering) (Google, February 2025, pp. 48–53, 54–56 and 65). I specified the output format, named the fields that matter, and paired generation with a concrete review question. The common instruction is “Act as a Kubernetes manifest reviewer. Return one YAML document with a brief audit comment.”

I ran all nine prompts through [kubectl-ai](https://github.com/GoogleCloudPlatform/kubectl-ai) v0.0.31 with [Qwen2.5-Coder-3B-Instruct](https://huggingface.co/Qwen/Qwen2.5-Coder-3B-Instruct-GGUF) locally via llama.cpp. I checked each draft against its prompt and edited the YAML before validation.

For example, the readiness draft put timing fields under `httpGet`, referenced an unnamed port and predicted a restart. I moved the timings to the probe, named the port `http` and corrected the audit comment. The Secret draft also assumed Redis automatically uses injected credentials. Its example now explains the missing configuration.

These are static exercises based on course lesson 5.3, including data injection, probes and scheduled work. Image references illustrate the contracts from the lessons. No cluster, Docker build or cloud account is required for review.

### Reproduce the checks

Run `rune portfolio` from the repository root with Python 3, PyYAML and kubeconform v0.8.0 installed. It checks all nine links, validates the 13 resources against Kubernetes 1.34 and Gateway API schemas downloaded from GitHub, then checks probe ports, volume mounts and routing.

To review a new draft, start a local llama.cpp server with the Q4_K_M model, alias `qwen2.5-coder-3b-instruct` and temperature 0. With kubectl-ai and GNU timeout installed, run the following command, adjusting the server address as needed.

```bash
LLAMACPP_HOST=http://127.0.0.1:18641 rune prompt app-readinessProbe.yaml
```

Replace the filename with any **NAME** above. The command uses the [shared instruction](scripts/manifest-prompt.txt) and prints the draft for review. It leaves the examples unchanged.

## Gateway API migration

I converted a [sample Ingress](gateway/ingress.yaml) with ingress2gateway v1.2.0. The [generated file](gateway/generated.yaml) contains a Gateway and an HTTPRoute. Both versions route HTTP requests for `campaign.example.com/offers` and its subpaths to [Service demo](gateway/service.yaml) on port 80. Its target port `http` resolves to port 8000 in [the baseline Pod](yaml/app.yaml).

| Responsibility | Ingress | Gateway API | Owner |
| --- | --- | --- | --- |
| Entry point | Selects the controller through ingressClassName | Gateway selects a GatewayClass and defines the HTTP listener on port 80 | Platform team, which manages shared infrastructure, TLS and attachment policies |
| Application routing | Rules on the same object match a host and path and select a Service | HTTPRoute attaches through parentRefs, matches the hostname and PathPrefix, and selects a backend through backendRefs | Application team, which owns the path, release and backend |

An HTTPRoute needs an accepting parent. This separation lets application teams change routing within permissions set by the platform team. Before using the conversion, check that a GatewayClass named `nginx` exists and the controller accepts the route. The converter warned that implicit self-signed HTTPS and URL normalization behavior do not transfer automatically. Only the HTTP rule is represented here.

Run `rune gateway` to repeat the file-based conversion. Install the CLI with `go install github.com/kubernetes-sigs/ingress2gateway@v1.2.0` and put the Go binary directory on PATH. The release uses this module path and requires the provider flag. See [Gateway API](https://gateway-api.sigs.k8s.io/) and the [Ingress migration guide](https://gateway-api.sigs.k8s.io/guides/getting-started/migrating-from-ingress-nginx/).

---

# kbot

A Go Telegram bot using [Cobra](https://github.com/spf13/cobra) for its CLI and [Telebot v4](https://pkg.go.dev/gopkg.in/telebot.v4) for Telegram messages. Tasks use [Rune](https://github.com/rune-task-runner/rune), not Make.

The bot is an independent Go module in `kbot/`. The existing `gohttps/` directory is unrelated and is not built by these tasks.

## Requirements

- Go 1.26.8 or newer, matching `kbot/go.mod`.
- Rune. Install with `go install github.com/rune-task-runner/rune/cmd/rune@latest` and ensure your Go binary directory is on `PATH`.
- A Telegram bot token from [BotFather](https://t.me/BotFather).

Telebot v4 is currently pinned to `v4.0.0-beta.10` in `kbot/go.mod`. The assignment's main requirement specifies v4, so this project does not use v3 from its older installation notes.

## Create and configure the bot

1. Open BotFather in Telegram and send `/newbot`.
2. Follow the prompts to choose a display name and a unique username ending in `_bot`.
3. Store the resulting token in the environment. In Bash, this avoids recording it in shell history:

   ```bash
   read -rsp 'Telegram token: ' TELE_TOKEN; echo
   export TELE_TOKEN
   ```

Do not commit or share the token. Revoke it through BotFather if exposed. The application reads the environment directly; it does not load `.env` files.

Bot link template: `https://t.me/<your_chosen_name>_bot`.
Replace this template with the actual BotFather username before submitting the assignment. No bot username or live token has been supplied for this repository.

Optionally send `/setcommands` to BotFather and configure:

```text
start - Introduction
help - Available commands
version - Bot version
```

## Install and run

```sh
git clone https://github.com/vladtara/new-project.git
cd new-project
rune deps
rune check
rune start
```

`rune start` builds `bin/kbot` and starts long polling. Stop it with Ctrl+C or SIGTERM. Run only one polling instance per token. An existing Telegram webhook must be removed before using long polling.

The binary also works directly:

```sh
./bin/kbot --help
./bin/kbot --version
./bin/kbot start --poll-timeout=15s
```

`TELE_TOKEN` is required only for `start`. The default polling timeout is 10 seconds; accepted values are greater than zero and at most one minute. The HTTP timeout is the polling timeout plus 10 seconds.

Without Rune:

```sh
cd kbot
go test -race ./...
go vet ./...
go build -o ../bin/kbot .
../bin/kbot start
```

## Telegram examples

- `/start`: introduction.
- `/help`: available commands and supported messages.
- `/version`: `kbot 0.1.0`.
- `hello`, ignoring case and surrounding spaces: `Hello! How can I help you?`
- Other text: echoes the original message as plain text.
- Unknown slash command: suggests `/help`.
- Photo, document, or sticker: acknowledges the received type without downloading it.
- Video, audio, voice, video note, animation, location, or contact: explains that the type is unsupported.

In groups, BotFather privacy settings control which messages Telegram delivers. Use a private chat for the initial smoke test.

## Development

```sh
rune --list
rune fmt
rune test
rune vet
rune build
rune check
```

Tests use an offline Telebot instance with a local HTTP test server. They exercise registered handlers and CLI validation without a Telegram token. A live end-to-end check still requires a real bot: start it, send `/start`, `hello`, a photo, and `/missing`, then check the replies.

Handler errors are logged without raw request details to avoid disclosing tokens or message content. The bot does not intentionally persist messages or media.

## Publish

After completing the live smoke test and replacing the bot link template, commit the intended files and push your branch:

```sh
git add README.md Runefile .gitignore kbot
git commit -m "Add Telegram bot with Cobra, Telebot v4 and Rune tasks"
git push -u origin HEAD
```

Repository: https://github.com/vladtara/new-project
