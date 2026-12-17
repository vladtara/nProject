# Repository Guidelines

## Project Structure

- `kbot/` is a standalone Go module. Keep Cobra commands in `cmd/` and Telebot handlers in `internal/bot/`. Place tests beside the code they exercise.
- `scripts/kubeplugin` reports Kubernetes pod metrics. See `scripts/README.md` for installation and sample output.
- `AsciiArtify/` contains Kubernetes and Argo CD manifests. Find sample images in `mvp/` and demo recordings in `doc/evidence/`.
- `Monitoring/` separates OpenTofu configuration in `infra/` from Helm charts in `charts/`. Shared lab scripts and runbooks live in `.docs/`.

## Build, Test, and Development Commands

Use Go 1.26.8 or newer and Rune. Run these commands from the repository root.

- `rune deps` downloads Go dependencies.
- `rune check` runs tests with the race detector, runs `go vet`, and builds `bin/kbot`.
- `rune start` builds the bot and starts Telegram polling. Export `TELE_TOKEN` first. The bot does not load `.env` files.
- `make arm` cross-compiles for Linux ARM64. `make test` runs tests in Docker on the host’s native architecture.
- `(cd Monitoring && rune check)` checks monitoring scripts for Bash syntax errors without provisioning resources.

## Coding Style and Naming

Run `rune fmt` to format Go code with standard tab indentation. Use mixed-case names such as `NewRootCommand` for exported functions and `handleText` for private helpers. Indent Bash and YAML with two spaces. Quote shell variable expansions.

## Testing Guidelines

Run `rune test` for offline Go tests. Use the standard `testing` package, `*_test.go` files, and table-driven cases with descriptive subtest names. Follow `TestRegisteredHandlers` to test replies through `httptest` without a live token. Cover new behavior and error paths. No minimum coverage percentage is configured.

For plugin changes, check `bash scripts/kubeplugin --help` locally. Verify metrics against the intended Kubernetes context before saving sample output.

## Commits and Pull Requests

Use short, imperative commit subjects like `Add Bash kubectl metrics plugin`. In pull requests, describe the affected component, link related issues, and list checks run. For deployment changes, include sanitized output or screenshots and identify the environment. Keep tokens, kubeconfigs, and OpenTofu state out of commits.
