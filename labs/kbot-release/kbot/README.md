# Kbot 0.1.0

The first Kbot Helm release includes Linux amd64 and arm64 container archives, a Helm 3 chart and SHA256SUMS. The bot supports /start, /help, /version and text replies. The default installation exercises the /version handler against a loopback Telegram API. No Telegram account is needed for this check.

[Download the Helm chart](https://github.com/vladtara/nProject/releases/download/v0.1.0/kbot-0.1.0.tgz) · [Source and lab](https://github.com/vladtara/nProject/tree/v0.1.0/labs/kbot-release)

## Install on kind

Use Helm 3, GitHub CLI, Docker and kubectl. Start with a single-node Linux kind cluster and its matching kubectl context. Change `arch` to `arm64` for an ARM node. The image name is a local tag. Preload the release archive before installing the chart.

```bash
arch=amd64
gh release download v0.1.0 --repo vladtara/nProject --dir kbot-download
cd kbot-download
sha256sum -c SHA256SUMS
node=$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}')
gzip -dc "kbot-0.1.0-$arch.tar.gz" | docker exec -i "$node" ctr -n k8s.io images import --platform "linux/$arch" -
chart=https://github.com/vladtara/nProject/releases/download/v0.1.0/kbot-0.1.0.tgz
helm install kbot "$chart" --set image.arch="$arch" --wait --timeout 2m
kubectl logs deployment/kbot
```

Expect `Demo reply verified: kbot 0.1.0`. For another Kubernetes distribution, import the image into each eligible node or mirror it to your registry and override `image.repository`. The image path is `<repository>/kbot:0.1.0-<arch>`.

## Enable live Telegram polling

Use a valid BotFather token. Stop other polling instances and remove existing webhooks for this token first. Run these Bash commands in the same namespace and shell as the installation.

```bash
read -rs -p 'BotFather token ' token
printf '%s' "$token" | kubectl create secret generic kbot-telegram --from-file=TELE_TOKEN=/dev/stdin
unset token
helm upgrade kbot "$chart" --reuse-values --set TELE_TOKEN.existingSecret=kbot-telegram --atomic --timeout 2m
```

Send /version to your bot in Telegram. Keep one replica per token. The live token stays in your Secret. Demo testing does not verify connectivity to Telegram. To remove the installation, run `helm uninstall kbot` and delete the Secret you created with `kubectl delete secret kbot-telegram`.
