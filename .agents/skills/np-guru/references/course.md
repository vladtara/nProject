# Course and implementation map

Read the relevant local transcript and its companion PDF before selecting technology. Paths below are relative to `docs/course-resources/`. Use numbered lines from the transcript or PDF pages in the lab README. The existing tutor helper prints both, for example from the repository root:

```sh
python3 .agents/skills/tutor/scripts/inspect_materials.py --lesson 7.5
```

The source folder is private and may be absent on a fresh checkout. When absent, use repository examples and upstream documentation, disclose the gap and avoid inventing course citations.

| Design decision | Course starting point | Local implementation to inspect |
| --- | --- | --- |
| Scope a small working change and its tests | 1.1, 1.7, 2.4–2.5 | kbot/cmd, kbot/internal/bot, root Runefile |
| Image layers, builds, registry and kind | 3.3–3.5 | Dockerfile, demo/dive. Lesson 3.5 is an outline. Translate automation to Rune. |
| Cluster components, service discovery and sync | 4.4–4.6 | AsciiArtify/mvp. Adapt the Argo CD example to Flux. |
| Namespaces, selectors, storage, probes and packaging | 5.1–5.5 | scripts/kubeplugin, Monitoring/charts |
| Reconciliation, CI, release and rollback | 6.1–6.3, 6.5 | Separate the build of a versioned artifact from Flux consumption. |
| OpenTofu state, modules, Flux and preview environments | 7.3, 7.4, 7.5 | Monitoring/infra/cluster and platform. 7.4 has only TXT. 7.5 covers OCI, Gateway API and preview environments. |
| Secrets and least privilege | 8.1–8.4 | Use dummy data, scoped RBAC and SOPS when needed. Never package credentials. |
| Logs, metrics, traces and verification | 9.1–9.4 | Monitoring/README.md and evidence. Choose signals that answer the lab question. |
| Handover and incident review | 10.1 | Document symptoms, decisions, diagnostics and recovery. |

## Architecture references

- [abox](https://github.com/den-vasyliev/abox) and [its Flux bootstrap](https://github.com/den-vasyliev/abox/blob/main/bootstrap/flux.tf) inform the control-plane and dependency ordering. This starter uses a lab-local digest and direct Flux sources. For a requested multi-version or PR preview lab, model a ResourceSetInputProvider and ResourceSet with scoped selectors and cleanup. Use the relevant Gateway, kagent, Qdrant or Phoenix components only when the problem calls for them.
- [Rune](https://github.com/rune-task-runner/rune) is the entry point for every automation task. Use Runefile dependencies for sequencing and separate Bash helpers when state must persist across commands. Prefer syntax supported by the installed Rune. Run `rune analyze` and inspect `rune --dry-run run`.
- For version-sensitive changes verify the [kind provider](https://registry.opentofu.org/providers/tehcyx/kind/latest), [Flux Operator](https://fluxoperator.dev/docs/crd/fluxinstance/), [OCIRepository](https://fluxcd.io/flux/components/source/ocirepositories/) and [Kustomization](https://fluxcd.io/flux/components/kustomize/kustomizations/) contracts.
