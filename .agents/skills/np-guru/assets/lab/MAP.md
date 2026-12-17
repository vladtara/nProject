# __LAB__ resource map

```mermaid
flowchart TD
  Rune["rune run"] --> T["OpenTofu · bootstrap/main.tf"]
  T --> K["kind_cluster.lab · np-__LAB__"]
  K --> F["Flux Operator → FluxInstance"]
  K --> R["lab-registry · ClusterIP 5000"]
  D["releases/"] -->|rune sync · loopback| R
  R -->|digest| O["OCIRepository/releases"]
  F --> O
  O --> C["releases-crds · namespace and CRDs"]
  C -->|dependsOn prerequisite| A["releases-apps"]
  A --> S["Service/web → Deployment/web"]
  V["rune verify"] -->|API proxy| S
```

| Owner | Resources | Readiness signal |
| --- | --- | --- |
| OpenTofu | Dedicated kind cluster with one control plane and optional workers | Nodes Ready |
| Rune bootstrap | Flux Operator, FluxInstance, temporary OCI registry in flux-system | FluxInstance Ready and registry /v2/ responds |
| Flux | Source and ordered Kustomizations, namespace np-__LAB__, web service and deployment | Both stages report the same applied revision |
| Rune test | Read-only HTTP request through the lab API server | Default NGINX page returned |

The registry uses pod storage. Re-run `rune sync` if it restarts. Destroying the cluster removes all lab data.
