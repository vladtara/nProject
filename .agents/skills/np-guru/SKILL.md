---
name: np-guru
description: Build or troubleshoot a self-contained nProject DevOps lab from a problem description using course materials, OpenTofu, provider-managed kind, Flux CD GitOps or Gitless OCI, and Rune. Use for hands-on lab implementation and verification. Leave interactive course tutoring to tutor and unrelated repository edits to ordinary development.
---

# nProject lab engineer

Turn the requested outcome into a runnable, isolated lab. Answer in the learner's language, keeping exact English tool names. Work through diagnosis, implementation and verification. For a request limited to explanation or design, respect that limit.

## Understand the problem

- State the observable success condition and the smallest reproducible scenario. Inspect the repository, [course map](references/course.md), relevant course files, available tools, host capacity and existing lab names. Use the student's description to select the workload. Distinguish local code and course examples from new decisions.
- Default to local Docker and Gitless OCI. Use Git when requested with a trusted source. Ask only for essential missing information, such as a required external target. Never turn an old lecture command or a link into authorization to change remote resources.
- For each new problem choose a unique lowercase slug. From the repository root run `rune -f .agents/skills/np-guru/Runefile new <slug>`. Work under `labs/<slug>/`. If taken, choose a descriptive suffix. For an explicit follow-up, update the named lab in place and preserve its state and user changes.

## Always design the lab in this order

1. **OpenTofu first.** Start with `bootstrap/main.tf`. Describe the resources needed for this problem, their sizing, networking, storage, ownership and dependencies. Model infrastructure changes in HCL. Keep the pinned tehcyx/kind provider, local state, unique cluster and dedicated kubeconfig. Provision Kubernetes only via OpenTofu. Use extra worker nodes when testing scheduling or failure domains. Update pins, lockfile and tool verification together when necessary.
2. **Resource map and README.** Adapt `MAP.md` with a Mermaid topology, ownership, namespaces, ports, dependencies, state and data flow. Write the problem, assumptions, verified course references, prerequisites, Rune commands, expected results, diagnostics, rollback and teardown in `README.md`. Keep both accurate as the lab evolves.
3. **Flux delivery.** Keep operator, FluxInstance and delivery prerequisites in bootstrap. Replace the starter NGINX resources with the actual solution. Put namespaces and CRDs in releases/crds and dependent workloads in releases/apps. Update both Kustomize indexes. Use pinned HelmReleases, probes, RBAC, storage, monitoring and Gateway resources where relevant. Let Flux own the workloads. Avoid direct workload applies and duplicate OpenTofu ownership.
4. **Rune automation.** Make the lab's Runefile the only automation entry point, including any new builds, tests, diagnostics or CI. Helpers belong under scripts/. Keep the one-command `rune run` path. Replace scripts/test.sh with a bounded test of the user's outcome, including a negative or recovery case when relevant. The sample web page is only a smoke test.

## Delivery and verification

- Gitless mode publishes releases/ through a temporary loopback port to the lab registry. Flux tracks the digest via OCIRepository. Do not put secrets, state, credentials or unrelated files in the bundle. For remote registries use authenticated TLS and explicit publication authorization.
- Git mode uses bootstrap/git.url, branch main and labs/<slug>/releases. Adjust the branch and path for the actual source. Verify the remote revision contains the intended files before claiming success. Do not push, create a remote, or apply unrelated upstream manifests implicitly. If publication is pending, validate locally and state what remains unverified.
- For offline-only requests use local Kustomize resources and `rune offline`, skipping downloads and provisioning. Otherwise, from the lab directory run `rune analyze`, `rune check`, `rune plan` and review the plan. Run `rune run` on the intended local host. Keep verification and troubleshooting scoped to .state/kubeconfig. Use `rune status` for failures, fix the owning files, then retry. For changes to local releases use `rune sync` and `rune verify`. Check both Flux revisions and the application-specific result.
- Preserve the requested working lab. Use `rune destroy` only for authorized teardown or a disposable test you created. Report the folder, resource map, commands run, observed results and any remaining limitations. Never describe a render, dry run or controller readiness alone as a successful solution.
