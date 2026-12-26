# Talos Config Standards

- **Version sources**: Bump `talos_version` / `kubernetes_version` per cluster in
  `clusters/<cluster>/talos/cluster.yaml`, and keep `talosctl` pinned in `infrastructure/mise.toml` at the newest
  version used across the fleet. The installer image is derived at config generation time from each profile's
  `schematic` + `talos_version`; never add `installer.image` to `talos/patches/`.
- **Schematics**: Store declarative Image Factory YAML under `hosts/ps02sn/pxe/schematics/` and pin schematic IDs in
  `clusters/<cluster>/talos/cluster.yaml` profiles.
- **Patch order**: Patches apply in the order listed per profile in `cluster.yaml` (`talos/patches/<name>.yaml` for
  shared fleet/hardware patches; `@cluster/<name>` for `clusters/<cluster>/talos/patches/<name>.yaml`). Keep `common`
  first and role/hardware-specific last.
- **Secrets & public-repo hygiene**: Never commit plaintext `secrets.yaml`, `talosconfig`, `kubeconfig`, or `generated/`
  output. Encrypt Talos secrets and secret patches with SOPS + `age` (`*.sops.yaml`) using the host-only `age` key
  (`~/.config/sops/age/keys.txt`, never mounted in the dev container).
- **Explicit cluster targeting**: All `talos:*` tasks require `TALOS_CLUSTER=<cluster>` (never defaulting to
  `CLUSTER=cl01tl`).
- **Adding a node**: Add it to `clusters/<cluster>/talos/cluster.yaml` (control planes first, then workers; order drives
  rolling operations), then add a docs page under `docs/docs/Hardware/`.
- **Rolling safety**: One node at a time; control planes before workers; wait for health between nodes (the tasks do
  this). Never upgrade or apply to more than one control plane concurrently (etcd quorum).
- **Upgrade order**: (1) `mise run check:talos`, (2) Talos image `TALOS_CLUSTER=<c> mise run talos:cluster:upgrade`, (3)
  `TALOS_CLUSTER=<c> mise run talos:cluster:upgrade-k8s` dry-run then `--apply`, (4)
  `TALOS_CLUSTER=<c> mise run talos:node:list` to verify versions. Check the Talos/Kubernetes support matrix before
  bumping.
- **Stateful storage nodes (`cl01tl`)**: Verify `rook-ceph`, `cnpg`, `garage`, and `openbao` health (automated via
  `workload_checks` in `cluster.yaml`) before rebooting or upgrading worker nodes, and wait for healthy status between
  nodes.
- **Scripts**: Task scripts live in `.mise/tasks/talos/<group>/<name>`, share helpers in `.mise/lib/talos.sh`, and must
  pass `mise run check:bash`, `mise run check:talos`, and `mise run test:bash`.
