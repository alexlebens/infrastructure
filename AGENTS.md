# Agent Guidelines (Infrastructure)

- **Git & Safety**: Read-only git (`status`, `diff`, `log`). Cluster access uses the read-only `agent-readonly@cl01tl`
  RBAC context for `kubectl` (no mutations, `secrets`, or `pods/exec`) and the read-only `reader@cl01tl` (`os:reader`)
  context for `talosctl` diagnostics on `cl01tl` (pass `-n <node-ip>`); always include explicit `--context` on both
  `kubectl` and `talosctl` commands (including host commands provided to the user). Prompt the user to run mutating
  `kubectl`/`talosctl`, non-`cl01tl` `talosctl`, or host commands.
- **GitOps & State**: Declarative edits only via `clusters/<cluster>/helm/`, `clusters/<cluster>/talos/`, `talos/`, or
  `tofu/`. Never edit generated outputs directly. Talos secrets (`*.sops.yaml`) are SOPS-encrypted with a host-only
  `age` key; validate Talos configs in CI or the dev container with dummy secrets via `mise run check:talos`. Use
  `/workspace/tmp/` for scratch files.
- **Helm**: Scaffolding via `mise run new-chart <name> [ns]`; validate via `mise run check-chart <name>` (runs repos,
  build, lint, render, trivy, kubeconform). Use `bjw-s/app-template` v5 with chart alias matching `<app-name>`.
- **Images**: Pin tag and digest (`<tag>@sha256:<hash>`); prefer Docker Hub; never `latest`.
- **Storage**: S3 buckets are managed via OpenTofu in `tofu/buckets/` (`s3-bucket:` in `values.yaml`). Never create
  ad-hoc or embed MinIO subcharts.
- **Harbor**: Projects, quotas, proxy-cache bindings, and retention policies (`ci-images`, `images`, `models`) are
  managed via OpenTofu in `tofu/harbor/locals.tf`. Never change them in the Harbor UI. Plan/apply run via
  `tofu-harbor-plan` and `tofu-harbor-apply` workflows. Registries and proxy-project retention rules are not managed.
- **Conventions**: Consult `helm-chart-authoring` skill for ordering and modular refs (`databases-*`, `secrets-openbao`,
  `storage-s3`, `auth-sso`). Consult `.agents/rules/talos-core.md` and the `talos` skill for multi-cluster Talos
  operations (`TALOS_CLUSTER=<cluster> mise run talos:*`).
- **Formatting**: Always format edited files with `mise x -- prettier --write <files>` (respecting `.prettierignore`)
  and verify with `mise run check:prettier` (or `mise x -- prettier --check <files>` if unrelated files are dirty)
  before finishing so CI's `prettier.yaml` workflow passes.
- **Documentation Sync**: Any addition, removal, or modification to applications, charts, hosts, schedules, or
  infrastructure configuration MUST be reflected in the sibling `docs/` repository (following
  `docs/.agents/rules/docs-core.md`).
