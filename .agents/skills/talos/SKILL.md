---
name: talos
description:
  Multi-cluster Talos Linux fleet lifecycle (cl01tl, cl02tl, cl03tl) in infrastructure/ — generating/applying machine
  configs with SOPS-encrypted secrets, rolling Talos image upgrades, Kubernetes upgrades, reboots, and node recovery
  using TALOS_CLUSTER=<cluster> mise run talos:* tasks.
---

# Talos Fleet Operations

Edit configs, patches, and schematics in `infrastructure/` (`talos/`, `hosts/ps02sn/pxe/schematics/`, and
`clusters/<cluster>/talos/`) and validate inside the dev container with `mise run check:talos` (dummy secrets + Trivy
secret scan). Read-only `talosctl` diagnostics on `cl01tl` run directly inside the dev container via
`mise -C infrastructure x -- talosctl -n <node-ip> ...` using the `reader@cl01tl` (`os:reader`) context (no default
nodes are configured, so `-n <node-ip>` is required). Run mutating `talosctl`, non-`cl01tl` clusters (`cl02tl`,
`cl03tl`), `sops`, and `talos:*` cluster mutations on the host from `/Users/alexlebens/projects/infrastructure` where
the `age` key (`~/.config/sops/age/keys.txt`) and admin contexts live.

Every cluster-targeted task requires `TALOS_CLUSTER=<cluster>` (it never defaults to `cl01tl`). Inventory:
`clusters/<cluster>/talos/cluster.yaml`.

## Quick reference

| Goal                                          | Command                                                                                                                                           |
| --------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------- |
| Validate all clusters (dummy secrets + Trivy) | `mise run check:talos` / `mise run talos:config:validate`                                                                                         |
| Render config locally                         | `TALOS_CLUSTER=<cluster> mise run talos:config:gen [--dummy-secrets] <node\|profile>`                                                             |
| Clean generated configs                       | `mise run talos:config:clean`                                                                                                                     |
| Versions per node                             | `TALOS_CLUSTER=<cluster> mise run talos:node:list`                                                                                                |
| Preview config change                         | `TALOS_CLUSTER=<cluster> mise run talos:node:diff <node>`                                                                                         |
| Apply config                                  | `TALOS_CLUSTER=<cluster> mise run talos:node:apply <node> [--mode no-reboot\|staged\|reboot]`                                                     |
| Apply config (all, rolling)                   | `TALOS_CLUSTER=<cluster> mise run talos:cluster:apply`                                                                                            |
| Reboot                                        | `TALOS_CLUSTER=<cluster> mise run talos:node:reboot <node>`                                                                                       |
| Node health                                   | `TALOS_CLUSTER=<cluster> mise run talos:node:health <node> [-- --wait]`                                                                           |
| Image upgrade (one)                           | `TALOS_CLUSTER=<cluster> mise run talos:node:upgrade <node>`                                                                                      |
| Image upgrade (all, rolling)                  | `TALOS_CLUSTER=<cluster> mise run talos:cluster:upgrade`                                                                                          |
| K8s upgrade                                   | `TALOS_CLUSTER=<cluster> mise run talos:cluster:upgrade-k8s` (dry-run), then `--apply`                                                            |
| Health (cluster / workloads)                  | `TALOS_CLUSTER=<cluster> mise run talos:cluster:health [-- --wait]`, `TALOS_CLUSTER=<cluster> mise run talos:cluster:workload-health [-- --wait]` |
| Regenerate creds                              | `TALOS_CLUSTER=<cluster> mise run talos:creds:talosconfig`, `TALOS_CLUSTER=<cluster> mise run talos:creds:kubeconfig`                             |

## Version bump runbook

1. Edit `talos_version` / `kubernetes_version` in `clusters/<cluster>/talos/cluster.yaml` and keep `talosctl` pinned in
   `infrastructure/mise.toml` at the newest fleet version. Update `hosts/ps02sn/pxe/schematics/` and schematic IDs in
   `cluster.yaml` if extensions changed (https://factory.talos.dev).
2. `mise install && mise run check:talos`.
3. On the host: `TALOS_CLUSTER=<cluster> mise run talos:node:diff <node>` for one node of each profile.
4. Talos: upgrade one worker first as a canary (`TALOS_CLUSTER=<cluster> mise run talos:node:upgrade <worker>`), then
   `TALOS_CLUSTER=<cluster> mise run talos:cluster:upgrade`.
5. Kubernetes: `TALOS_CLUSTER=<cluster> mise run talos:cluster:upgrade-k8s`, review dry-run, then
   `TALOS_CLUSTER=<cluster> mise run talos:cluster:upgrade-k8s -- --apply`.
6. `TALOS_CLUSTER=<cluster> mise run talos:node:list`; update `docs/` hardware/version references.

## Troubleshooting

Read-only `dmesg`, `get machinestatus`, `services`, `containers`, and `etcd status` / `etcd members` can be run on
`cl01tl` from the dev container with `-n <ip>` (using the default `reader@cl01tl` context); `rollback` and other
clusters (`cl02tl`, `cl03tl`) require the host.

- Node not returning after upgrade: `talosctl --context <cluster> -n <ip> dmesg | tail`,
  `talosctl --context <cluster> -n <ip> get machinestatus`; check console.
  `talosctl --context <cluster> rollback -n <ip>` reverts to the previous image.
- etcd: `talosctl --context <cluster> -n <cp-ip> etcd status` / `etcd members`.
- Apply rejected: run `TALOS_CLUSTER=<cluster> mise run talos:node:diff <node>`; use `--mode staged` to apply on next
  reboot.
- Pods stuck draining: `kubectl --context admin@<cluster> get pdb -A`; check Rook/CNPG/VolSync before rebooting storage
  nodes (see `kubernetes` skill).
