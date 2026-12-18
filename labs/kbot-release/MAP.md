# Kbot release

```mermaid
flowchart TD
  GH[GitHub Actions] --> R[Rune]
  R -->|OpenTofu kind provider| K[np-kbot-release]
  K --> F[flux-system / Flux Operator + FluxInstance]
  R -->|OCI over loopback| O[lab-registry:5000]
  O --> F
  F --> C[releases-crds / namespaces]
  C --> A[releases-apps / HelmRelease]
  A --> P[np-kbot-release / kbot]
  S[Kubernetes Secret] -->|TELE_TOKEN| P
  R -->|gh release create + upload| G[GitHub Release]
  G -->|helm install from URL| T[kbot-install / acceptance test]
```

One node, one polling replica per release, no public ingress. OpenTofu state stays in
`bootstrap/`. The kubeconfig and downloaded artifacts stay in `.state/`.
