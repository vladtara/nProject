# Kbot CI/CD

```mermaid
flowchart LR
  dev[push develop] --> ci[GitHub Actions + Rune]
  ci --> make[Makefile / Dockerfile]
  make -->|linux/amd64| pkg[ghcr.io/vladtara/kbot]
  ci -->|commit image.tag| git[develop / labs/kbot-cicd/helm]
  tofu[OpenTofu kind provider] --> cluster[np-kbot-cicd]
  cluster --> flux[Flux Operator / flux-system]
  flux -->|OCI releases-crds| cd[Argo CD / argocd]
  flux -->|OCI releases-apps| app[Application kbot]
  app --> cd
  git -->|Helm values| cd
  cd -->|automated sync| pod[kbot / np-kbot-cicd]
  pkg -->|image| pod
  pod --> test[Verify revision, image and /version]
```

One disposable node per runner and a separate local cluster. Only the registry on port 5000
is forwarded temporarily to loopback. Argo CD uses internal Services. No public bot port.
Local state stays under bootstrap/ and .state/. The bot has no persistent volume.
