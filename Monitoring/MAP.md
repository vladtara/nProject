# Модуль 5 · карта ресурсів

```mermaid
flowchart TD
  T[OpenTofu] --> K[kind monitoring]
  K --> H[Helm provider]
  H --> M[MetalLB]
  H --> R[Registry + PVC]
  H --> U[Uptime Kuma + PVC]
  D[Rune · Go build + Docker push] --> R
  O[Rune · OCI manifests] --> R
  R --> F[Flux OCIRepository]
  F --> N[releases-crds · namespace rollout]
  N --> A[releases-apps · workloads]
  M --> L[Service version · LoadBalancer port 80]
  U -->|Keyword GET| L
  L -->|Blue| B[v1.0.0 · 8080]
  L -->|Canary| P[NGINX weighted round robin]
  P -->|3| B
  P -->|1| G[v2.0.0 · 8080]
  L -->|Green| G
```

Один IP зберігається для всіх фаз. У кожен момент Service вибирає тільки один backend. Canary використовує два внутрішні Service, що ведуть до окремих Deployment. Після переходу на Green балансер скеровує запити прямо до v2. Внутрішній реєстр слухає NodePort 30500, доступ з хоста через 127.0.0.1:5000. Дашборд доступний через локальний port-forward на 3001.
