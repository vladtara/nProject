# Monitoring Codespace implementation plan

**Goal:** Run the version rollout assignment in a dedicated Codespace and preserve real Uptime Kuma dashboard evidence.

**Architecture:** Rune invokes saved Bash scripts. tenv installs the pinned OpenTofu version. Separate OpenTofu states create kind first and install Helm releases after the Kubernetes API is available. Argo CD will own the application deployments.

**Constraints:** Use `tehcyx/kind` 0.13.0, `hashicorp/helm`, Uptime Kuma, and the existing `vladtara/responcer` application. Keep this assignment in `Monitoring/`. Do not use the existing AsciiArtify Codespace. Do not commit credentials, state, or generated tool binaries.

## Preparation and bootstrap

- [x] Prepare `Monitoring/Runefile`, pinned tools, separate cluster/platform OpenTofu roots, and local Helm charts for the registry, Kuma, and MetalLB address pool.
- [x] Prepare saved scripts for creating one Codespace, copying only source inputs, installing project-local tools, applying the stack, and verifying readiness.
- [x] Validate Rune and Bash syntax and plain chart YAML. Verify the referenced binary archive entries exist.
- [x] Run chart rendering and OpenTofu validation in the Codespace. Both OpenTofu roots validated and all three local charts passed Helm lint.
- [x] Show the saved scripts for approval before running cloud writes or installing tools, as required by the supplied AGENTS.md. User approved execution.
- [x] Create a 4-core, 16-GB Codespace. Run the approved scripts and verify the kind API, Helm releases, persistent volumes, registry, and Uptime Kuma UI.

## Application and evidence

- [ ] Prepare a dedicated `monitoring-lab` branch of `vladtara/responcer`. Add a plain-text version endpoint without changing the existing API contract. Build v1.0.0 and push it to the in-cluster registry through the Codespace's loopback port.
- [ ] Add an application Helm chart to that branch and bootstrap its Argo CD Application through a Helm release managed by OpenTofu. Publish the branch only when authorized.
- [ ] Create the stable LoadBalancer Service. Verify its assigned IP from the Codespace and from Kuma's namespace.
- [ ] Configure Kuma's first Keyword monitor against the LoadBalancer IP and record multiple successful checks for `Version: 1.0.0`.
- [ ] Change the application version to 2.0.0, build and push the second image, and create a separate deployment through GitOps.
- [ ] Use an HTTP proxy with explicit 3:1 backend weights for the canary stage. Measure the response distribution. Do not claim that three pods plus one pod guarantees exactly 25% HTTP traffic.
- [ ] Switch the stable Service selector to v2 for blue-green cutover, then verify every sampled response is `Version: 2.0.0`.
- [ ] Add Kuma's second Keyword monitor, keep both monitors and their history on the same status page, and record real browser screenshots or video.
- [ ] Publish the reviewed evidence when authorized and verify the public raw artifact URL. A live public admin UI is unnecessary for the local assignment option.

## Review focus

- Repeating the launcher must reuse the recorded Codespace and never silently adopt another instance.
- A changed kind definition must not silently replace the cluster or lose Kuma history.
- An absent kubeconfig must fail before the Helm provider can select another cluster.
- Node image pulls must reach the Helm-managed registry using the same image names as host-side pushes.
- The MetalLB range must come from the actual Docker network and exclude occupied addresses.
- Record expected v1 Keyword failures after v2 cutover honestly. They do not necessarily indicate an HTTP outage.

Bootstrap evidence is saved under `Monitoring/evidence/`. Application monitoring history and dashboard recordings remain pending.

## Execution notes

- Created `monitoring-kind-lab-g4wx7g4qj5whwx45` with 4 CPUs and 16 GB RAM.
- Verified pinned tool downloads; tenv installed OpenTofu 1.13.11 with checksum and PGP verification.
- Initial kind creation failed because the generated Docker volume specification included a colon in the mount destination. Mounting `/etc/containerd/certs.d` and placing `localhost:5000/hosts.toml` below it resolved the failure; the kind node reached Ready.
- OpenTofu formatting found alignment differences in the platform configuration. Corrected and verified with the final remote format check.
- All five Helm releases deployed, registry and Kuma PVCs bound, and both UI HTTP responses verified. Followed Kuma's initial `/setup-database` redirect when validating its HTML.
- A scratch test image was built and pushed at `localhost:5000`, then pulled through kind's containerd mirror. Both OpenTofu stages validated and returned no-change plans.
- Registered private Codespace ports 3001 and 8080, collected actual command output, and copied provider lockfiles into the local source tree.
- Independent code review found no important bootstrap issues. Updated the stale preparation-only README status. No commit or push was performed.
