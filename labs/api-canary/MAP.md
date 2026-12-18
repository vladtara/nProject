# API canary

```mermaid
flowchart TD
  T[OpenTofu + kind] --> K[np-api-canary single node]
  K --> F[flux-system / Flux Operator + FluxInstance]
  R[Rune] -->|OCI digest via loopback| O[lab-registry:5000]
  O --> F
  F --> C[releases-crds / namespace]
  C --> A[releases-apps / np-api-canary]
  A --> G
  U[127.0.0.1:8080/api/] -->|kubectl port-forward| G[Service ambassador:80]
  G --> P[NGINX sidecar:8181 / QA verification]
  P --> B[Ambassador:8080 / Service annotations]
  B -->|default| S[current-version-api:80 → 8080]
  B -->|x-mode qa| Q[new-version-api:80 → 8080]
  S --> N[NATS:4222]
  Q --> N
  N --> M[ascii, data, img]
  B --> W[front]
  M --> D[MySQL:3306 / Redis:6379]
```

OpenTofu owns the node and local kubeconfig. Bootstrap owns Flux, the local registry and
private inputs. Flux owns the final applications. Each API mounts its own ConfigMap
and reads its own Secret. The QA credential stays outside OCI. NATS has a 1 GiB local PVC. State lives under
`bootstrap/` and `.state/`. Registry and database storage are ephemeral. The temporary
Helm reproduction uses a separate namespace and no shared service names.
