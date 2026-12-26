# Talos Fleet Configuration

Managed with [mise](https://mise.jdx.dev) from the `infrastructure/` root. Run `mise install` once, then `mise tasks` to
list everything.

Shared hardware and fleet patches live in `talos/patches/`; Image Factory schematics live in `hosts/ps02sn/pxe/schematics/`.
Per-cluster manifests, SOPS-encrypted secrets (`secrets.sops.yaml`), and cluster overrides live under
`clusters/<cluster>/talos/`.

Every cluster-targeted task requires `TALOS_CLUSTER=<cluster>` so commands never default to `cl01tl`.

| Goal                                          | Command                                                                                                           |
| :-------------------------------------------- | :---------------------------------------------------------------------------------------------------------------- |
| Validate all clusters (dummy secrets + Trivy) | `mise run check:talos` (or `mise run talos:config:validate`)                                                      |
| Render config locally                         | `TALOS_CLUSTER=<cluster> mise run talos:config:gen [--dummy-secrets] <node\|profile>`                             |
| Clean generated configs                       | `mise run talos:config:clean`                                                                                     |
| Show node/Talos/kubelet versions              | `TALOS_CLUSTER=<cluster> mise run talos:node:list`                                                                |
| Preview config changes                        | `TALOS_CLUSTER=<cluster> mise run talos:node:diff <node>`                                                         |
| Generate + apply config (waits for health)    | `TALOS_CLUSTER=<cluster> mise run talos:node:apply <node> [--mode no-reboot\|staged\|reboot]`                     |
| Promote CloudNativePG primaries off a node    | `TALOS_CLUSTER=<cluster> mise run talos:node:promote-primaries <node>`                                            |
| Pre-evict HA singletons off a node            | `TALOS_CLUSTER=<cluster> mise run talos:node:evict-singletons <node>`                                             |
| Upgrade Talos image on a node                 | `TALOS_CLUSTER=<cluster> mise run talos:node:upgrade <node>`                                                      |
| Reboot a node (wait)                          | `TALOS_CLUSTER=<cluster> mise run talos:node:reboot <node>`                                                       |
| Single-node health check                      | `TALOS_CLUSTER=<cluster> mise run talos:node:health <node> [-- --wait] [--timeout <dur>]`                         |
| Rolling apply / upgrade, all nodes            | `TALOS_CLUSTER=<cluster> mise run talos:cluster:apply` / `talos:cluster:upgrade`                                  |
| Kubernetes upgrade (dry-run, then apply)      | `TALOS_CLUSTER=<cluster> mise run talos:cluster:upgrade-k8s` / `-- --apply`                                       |
| Cluster / workload health                     | `TALOS_CLUSTER=<cluster> mise run talos:cluster:health [-- --wait]` / `talos:cluster:workload-health [-- --wait]` |
| Regenerate talosconfig / kubeconfig           | `TALOS_CLUSTER=<cluster> mise run talos:creds:talosconfig` / `talos:creds:kubeconfig`                             |

Upgrade procedure: bump `talos_version` / `kubernetes_version` in `clusters/<cluster>/talos/cluster.yaml` (installer
image is derived from each profile's `schematic` + `talos_version`), run `mise run check:talos`, then run
`talos:cluster:upgrade` and `talos:cluster:upgrade-k8s` on the host. See `.agents/skills/talos/SKILL.md`.

## Manual equivalents (reference)

The sections below show the underlying commands the tasks wrap (run on the host with SOPS decryption):

- [Reproducible Machine Configuration](https://docs.siderolabs.com/talos/latest/configure-your-talos-cluster/system-configuration/reproducible-machine-configuration#regenerate-your-machine-configuration)
- [Certificate Management](https://docs.siderolabs.com/talos/v1.8/security/cert-management#from-secrets-bundle)

### Regenerate Machine Configuration (`cl01tl` example)

```bash
sops -d clusters/cl01tl/talos/secrets.sops.yaml > /tmp/cl01tl-secrets.yaml
talosctl gen config cl01tl https://cl01tl-api.alexlebens.dev:6443 \
  --with-secrets /tmp/cl01tl-secrets.yaml \
  --kubernetes-version v1.37.4 \
  --talos-version v1.14.6 \
  --config-patch @talos/patches/common.yaml \
  --config-patch @clusters/cl01tl/talos/patches/common.yaml \
  --config-patch @talos/patches/rook-osd-node.yaml \
  --config-patch @talos/patches/topolvm-node.yaml \
  --output-types worker \
  --output clusters/cl01tl/talos/generated/nuc-worker.yaml
rm -f /tmp/cl01tl-secrets.yaml
```

### Regenerate Credentials

```bash
# Talosconfig
sops -d clusters/cl01tl/talos/secrets.sops.yaml > /tmp/cl01tl-secrets.yaml
talosctl gen config --with-secrets /tmp/cl01tl-secrets.yaml --output-types talosconfig -o /tmp/talosconfig cl01tl https://cl01tl-api.alexlebens.dev:6443
talosctl config merge /tmp/talosconfig
rm -f /tmp/cl01tl-secrets.yaml /tmp/talosconfig

# Kubeconfig
talosctl --context cl01tl kubeconfig -n 10.232.1.15
```
