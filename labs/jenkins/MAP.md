# Карта ресурсів Jenkins

```mermaid
flowchart TD
  A[Rune / OpenTofu] --> B[kind np-jenkins]
  B --> F[Flux Operator / flux-system]
  R[Rune sync] -->|loopback port-forward| O[OCI registry / flux-system:5000]
  O -->|releases digest| F
  F --> N[releases-crds / namespace np-jenkins]
  N --> H[releases-apps / HelmRelease jenkins]
  O -->|Helm chart| H
  H --> J[Jenkins StatefulSet / built-in executor]
  I[Local controller image / Go and Make] -->|kind node containerd| J
  U[Developer / localhost:8080] -->|kubectl port-forward| S[ClusterIP jenkins:8080]
  S --> J
  J -->|HTTPS / Pipeline from SCM| G[GitHub vladtara/nProject]
  J -->|workspace, builds, artifacts| P[5 GiB PVC]
```

OpenTofu керує кластером і записує kubeconfig у `.state/`. Bootstrap встановлює
Flux та тимчасовий registry. Flux узгоджує namespace і HelmRelease, а Helm
створює Service, StatefulSet, ConfigMap, PVC та Secret з паролем адміністратора.
Порт 5000 доступний у кластері, локальний тунель існує тільки під час sync.

Компіляція відбувається в контейнері Jenkins на єдиному executor. Окремих
agent Pods немає. Джерела та модулі Go завантажуються через HTTPS. Після
видалення кластера зникають історія та артефакти на PVC.
